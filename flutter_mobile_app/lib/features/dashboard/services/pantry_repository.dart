import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/offline/pantry_local_db.dart';
import '../models/manual_pantry_item_draft.dart';
import '../models/pantry_item.dart';

/// Dashboard-owned data access with an offline-first SQLite layer.
///
/// Reads: Supabase when reachable; otherwise the last synced SQLite snapshot.
/// Writes: go straight to Supabase when reachable. When offline they are
/// applied to the local cache and queued in `pending_ops`, then replayed on
/// the next successful load (the brief's pending → synced flow).
abstract interface class PantryRepository {
  Future<List<PantryItem>> fetchItems();

  /// Returns the id of the newly created item.
  Future<String> addItem(ManualPantryItemDraft draft);

  Future<void> updateItem(String id, ManualPantryItemDraft draft);

  Future<void> deleteItem(String id);

  factory PantryRepository.supabase() = _SupabasePantryRepository;

  /// True when the most recent write was queued locally (device offline).
  static bool get lastWriteWasOfflineFlag =>
      _SupabasePantryRepository.lastWriteWasOffline;
}

/// Items expired for longer than this many days are archived (status set to
/// 'expired') instead of being shown in the pantry. The rows stay in the
/// database so the household keeps its history and can still edit or delete
/// them later.
const int archiveGraceDays = 3;

class _SupabasePantryRepository implements PantryRepository {
  /// Set by the most recent write so the UI can tell the user their change
  /// was queued locally instead of synced.
  static bool lastWriteWasOffline = false;

  PantryLocalDb get _local => PantryLocalDb.instance;

  String _formatDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  Map<String, dynamic> _payloadFor(ManualPantryItemDraft draft) => {
        'item_name': draft.name,
        'category': draft.category,
        'expiry_date': _formatDate(draft.expiryDate),
        'quantity': draft.quantity,
        'status': 'active',
      };

  @override
  Future<List<PantryItem>> fetchItems() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) {
      throw StateError('A signed-in user is required to load pantry items.');
    }

    try {
      // Replay any writes queued while offline, then refresh from the cloud.
      await _flushPendingOps(client, user.id);
      await _archiveExpiredItems(client, user.id);
      final rows = await _selectRemote(client, user.id);
      final mapped = rows.map(PantryItem.fromSupabaseRow).toList();
      await _local.replaceCache(rows);
      return mapped;
    } on Exception catch (e) {
      if (!_isNetworkError(e)) rethrow;
      return _readCachedItems();
    }
  }

  Future<List<PantryItem>> _readCachedItems() async {
    final rows = await _local.readCache();
    return rows
        .where((row) => row['status'] == 'active')
        .map(PantryItem.fromSupabaseRow)
        .toList();
  }

  Future<List<Map<String, dynamic>>> _selectRemote(
    SupabaseClient client,
    String userId,
  ) async {
    final rows = await client
        .from('pantry_items')
        .select('id, item_name, expiry_date, category, quantity, status')
        .eq('user_id', userId)
        .eq('status', 'active')
        .order('expiry_date');
    return rows.cast<Map<String, dynamic>>();
  }

  Future<void> _flushPendingOps(SupabaseClient client, String userId) async {
    final ops = await _local.readPendingOps();
    if (ops.isEmpty) return;

    for (final op in ops) {
      final kind = op['op'] as String;
      final itemId = op['item_id'] as String;
      try {
        switch (kind) {
          case 'insert':
            final payload = _decodePayload(op['payload']);
            await client.from('pantry_items').insert({
              'id': itemId,
              'user_id': userId,
              ...payload,
            });
          case 'update':
            final payload = _decodePayload(op['payload']);
            await client
                .from('pantry_items')
                .update(payload)
                .eq('id', itemId)
                .eq('user_id', userId);
          case 'delete':
            await client
                .from('pantry_items')
                .delete()
                .eq('id', itemId)
                .eq('user_id', userId);
        }
      } on Exception {
        // Still unreachable or a server-side rejection: leave the queue
        // intact and retry on the next load.
        return;
      }
    }
    await _local.clearPendingOps();
  }

  Map<String, dynamic> _decodePayload(Object? raw) {
    if (raw is! String || raw.isEmpty) return {};
    final decoded = jsonDecode(raw);
    return decoded is Map ? Map<String, dynamic>.from(decoded) : {};
  }

  /// True when the failure means "the cloud is unreachable" rather than "the
  /// server rejected the request". Genuine PostgREST rejections (validation,
  /// RLS, auth) arrive as [PostgrestException] with an error code; everything
  /// else (socket errors, DNS failures, timeouts) is treated as offline.
  bool _isNetworkError(Object error) {
    if (error is PostgrestException) return error.code == null;
    return error is Exception;
  }

  Future<void> _archiveExpiredItems(SupabaseClient client, String userId) async {
    final cutoff =
        DateTime.now().subtract(const Duration(days: archiveGraceDays));
    final cutoffDate = _formatDate(cutoff);

    await client
        .from('pantry_items')
        .update({'status': 'expired'})
        .eq('user_id', userId)
        .eq('status', 'active')
        .lt('expiry_date', cutoffDate);
  }

  @override
  Future<String> addItem(ManualPantryItemDraft draft) async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) {
      throw StateError('A signed-in user is required to add pantry items.');
    }

    final payload = _payloadFor(draft);
    lastWriteWasOffline = false;
    try {
      final row = await client
          .from('pantry_items')
          .insert({'user_id': user.id, ...payload})
          .select('id')
          .single();
      return row['id'] as String;
    } on Exception catch (e) {
      if (!_isNetworkError(e)) rethrow;
      lastWriteWasOffline = true;
      // Offline: queue the insert and show it from the local cache.
      final localId = 'local-${DateTime.now().microsecondsSinceEpoch}';
      await _local.upsertCacheRow({
        'id': localId,
        ...payload,
        'sync_status': 'pending',
      });
      await _local.enqueueOp('insert', localId, payload: payload);
      return localId;
    }
  }

  @override
  Future<void> updateItem(String id, ManualPantryItemDraft draft) async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) {
      throw StateError('A signed-in user is required to modify pantry items.');
    }

    final payload = _payloadFor(draft);
    lastWriteWasOffline = false;
    try {
      await client
          .from('pantry_items')
          .update(payload)
          .eq('id', id)
          .eq('user_id', user.id);
    } on Exception catch (e) {
      if (!_isNetworkError(e)) rethrow;
      lastWriteWasOffline = true;
      await _local.upsertCacheRow({'id': id, ...payload, 'sync_status': 'pending'});
      await _local.enqueueOp('update', id, payload: payload);
    }
  }

  @override
  Future<void> deleteItem(String id) async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) {
      throw StateError('A signed-in user is required to modify pantry items.');
    }

    lastWriteWasOffline = false;
    try {
      await client.from('pantry_items').delete().eq('id', id).eq('user_id', user.id);
    } on Exception catch (e) {
      if (!_isNetworkError(e)) rethrow;
      lastWriteWasOffline = true;
      await _local.removeCacheRow(id);
      await _local.enqueueOp('delete', id);
    }
  }
}
