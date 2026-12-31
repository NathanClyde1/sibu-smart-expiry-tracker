import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart' show getDatabasesPath;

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

  /// Reactive flag reflecting whether the last pantry operation fell back to
  /// the local SQLite cache (offline) or reached Supabase.
  static ValueListenable<bool> get offlineListenable =>
      _SupabasePantryRepository.offlineNotifier;
}

/// Items expired for longer than this many days are archived (status set to
/// 'expired') instead of being shown in the pantry. The rows stay in the
/// database so the household keeps its history and can still edit or delete
/// them later.
const int archiveGraceDays = 3;

/// Generates a valid RFC-4122 v4 UUID for offline-created rows, since
/// `pantry_items.id` is a Postgres uuid column.
String generateUuidV4() {
  final rng = Random.secure();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  String hex(int b) => b.toRadixString(16).padLeft(2, '0');
  final s = bytes.map(hex).join();
  return '${s.substring(0, 8)}-${s.substring(8, 12)}-'
      '${s.substring(12, 16)}-${s.substring(16, 20)}-${s.substring(20)}';
}

class _SupabasePantryRepository implements PantryRepository {
  /// Set by the most recent write so the UI can tell the user their change
  /// was queued locally instead of synced.
  static bool lastWriteWasOffline = false;

  static final ValueNotifier<bool> offlineNotifier = ValueNotifier<bool>(false);

  PantryLocalDb get _local => PantryLocalDb.instance;

  String _formatDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  Map<String, dynamic> _payloadFor(ManualPantryItemDraft draft) => {
    'item_name': draft.name,
    'category': draft.category,
    'expiry_date': _formatDate(draft.expiryDate),
    'purchase_date': _formatDate(draft.purchaseDate),
    'storage_location': draft.storageLocation,
    'quantity': draft.quantity,
    'status': 'active',
  };

  /// Storage bucket for pantry photos. Public read; writes are restricted by
  /// storage policy to `/<user id>/...` paths (see supabase/schema.sql).
  static const _imagesBucket = 'pantry-images';

  /// Uploads a local photo to the user's folder and returns its public URL.
  Future<String> _uploadImage(
    SupabaseClient client,
    String userId,
    String localPath,
  ) async {
    final ext = localPath.split('.').last.toLowerCase();
    final contentType = ext == 'png' ? 'image/png' : 'image/jpeg';
    final path = '$userId/${DateTime.now().microsecondsSinceEpoch}.$ext';
    await client.storage
        .from(_imagesBucket)
        .upload(
          path,
          File(localPath),
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );
    return client.storage.from(_imagesBucket).getPublicUrl(path);
  }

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
      await _local.replaceCache(rows, user.id);
      offlineNotifier.value = false;
      return mapped;
    } on Exception catch (e) {
      if (!_isNetworkError(e)) rethrow;
      offlineNotifier.value = true;
      return _readCachedItems(user.id);
    }
  }

  Future<List<PantryItem>> _readCachedItems(String userId) async {
    final rows = await _local.readCache(userId);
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
        .select(
          'id, item_name, expiry_date, purchase_date, storage_location, '
          'category, quantity, status, image_url',
        )
        .eq('user_id', userId)
        .eq('status', 'active')
        .order('expiry_date');
    return rows.cast<Map<String, dynamic>>();
  }

  Future<void> _flushPendingOps(SupabaseClient client, String userId) async {
    // Only replay THIS account's queued ops; other users' offline writes stay
    // queued on-device until they sign in again.
    final ops = await _local.readPendingOps(userId);
    if (ops.isEmpty) return;

    for (final op in ops) {
      final kind = op['op'] as String;
      final itemId = op['item_id'] as String;
      try {
        String? localPhotoToClean;
        switch (kind) {
          case 'insert':
          case 'update':
            final payload = _decodePayload(op['payload']);
            final localPhotoPath =
                payload.remove('local_photo_path') as String?;
            // Never send a local filesystem path to Postgres as image_url.
            if (payload['image_url'] != null &&
                !_isRemoteUrl(payload['image_url'] as String?)) {
              payload.remove('image_url');
            }
            // Upload the offline photo first; if still offline this throws
            // and the whole operation stays queued for the next retry.
            if (localPhotoPath != null &&
                localPhotoPath.isNotEmpty &&
                await File(localPhotoPath).exists()) {
              payload['image_url'] = await _uploadImage(
                client,
                userId,
                localPhotoPath,
              );
              localPhotoToClean = localPhotoPath;
            }
            if (kind == 'insert') {
              await client.from('pantry_items').insert({
                'id': itemId,
                'user_id': userId,
                ...payload,
              });
            } else {
              await client
                  .from('pantry_items')
                  .update(payload)
                  .eq('id', itemId)
                  .eq('user_id', userId);
            }
          case 'delete':
            await client
                .from('pantry_items')
                .delete()
                .eq('id', itemId)
                .eq('user_id', userId);
        }
        // Remove each op as soon as it succeeds so a later failure never
        // replays (and duplicate-key-blocks) operations that already landed.
        await _local.removePendingOp(op['seq'] as int);
        if (localPhotoToClean != null) {
          try {
            await File(localPhotoToClean).delete();
          } on Exception {
            // Temp photo cleanup is best-effort only.
          }
        }
      } on PostgrestException catch (e) {
        // A retried insert that already landed (unique_violation) is done.
        if (kind == 'insert' && e.code == '23505') {
          await _local.removePendingOp(op['seq'] as int);
          continue;
        }
        // Still unreachable or a server-side rejection: keep the remaining
        // queue intact and retry on the next load.
        return;
      } on Exception {
        // Still unreachable or a network failure: leave remaining ops queued.
        return;
      }
    }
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
    if (error is SocketException ||
        error is HttpException ||
        error is TimeoutException) {
      return true;
    }
    // Storage upload failures wrap transport errors inside a StorageException.
    final message = error.toString();
    return message.contains('Failed host lookup') ||
        message.contains('SocketException') ||
        message.contains('Network is unreachable') ||
        message.contains('Connection closed') ||
        message.contains('Connection timed out') ||
        message.contains('Software caused connection abort');
  }

  bool _isRemoteUrl(String? url) => url != null && url.startsWith('http');

  /// Copies a camera/gallery photo into app-owned internal storage so it
  /// survives until connectivity returns and the upload queue runs.
  Future<String?> _persistOfflinePhoto(
    String itemId,
    String? sourcePath,
  ) async {
    if (sourcePath == null || sourcePath.isEmpty) return null;
    try {
      final ext = sourcePath.split('.').last.toLowerCase();
      final safeExt = ext.isEmpty || ext.length > 5 ? 'jpg' : ext;
      final dir = Directory('${await getDatabasesPath()}/offline_photos');
      await dir.create(recursive: true);
      final dest = '${dir.path}/$itemId.$safeExt';
      if (sourcePath != dest) {
        await File(sourcePath).copy(dest);
      }
      return dest;
    } on Exception {
      return sourcePath;
    }
  }

  Future<void> _archiveExpiredItems(
    SupabaseClient client,
    String userId,
  ) async {
    final cutoff = DateTime.now().subtract(
      const Duration(days: archiveGraceDays),
    );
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

    lastWriteWasOffline = false;
    offlineNotifier.value = false;
    // Generate the primary key up front and use it for BOTH the online insert
    // and any offline-queue fallback. If the server commits the online insert
    // but the response is lost (timeout/drop), replaying the queued insert
    // uses the same id and is safely ignored via the 23505 handler in
    // _flushPendingOps instead of creating a duplicate item.
    final itemId = generateUuidV4();
    try {
      // Upload any new photo first so the insert can carry its public URL. A
      // network failure here drops into the offline queue below, which keeps
      // a local copy of the photo for deferred upload.
      var imageUrl = draft.imageUrl;
      if (draft.imagePath != null) {
        imageUrl = await _uploadImage(client, user.id, draft.imagePath!);
      }
      final payload = {
        ..._payloadFor(draft),
        if (imageUrl != null) 'image_url': imageUrl,
      };
      await client.from('pantry_items').insert({
        'id': itemId,
        'user_id': user.id,
        ...payload,
      });
      return itemId;
    } on Exception catch (e) {
      if (!_isNetworkError(e)) rethrow;
      lastWriteWasOffline = true;
      offlineNotifier.value = true;
      // Offline: keep the photo on-device for display now and upload it
      // before replaying the queued insert once back online.
      final localId = itemId;
      final localPhotoPath = await _persistOfflinePhoto(
        localId,
        draft.imagePath,
      );
      final remoteImageUrl = _isRemoteUrl(draft.imageUrl)
          ? draft.imageUrl
          : null;
      await _local.upsertCacheRow({
        'id': localId,
        ..._payloadFor(draft),
        'image_url': localPhotoPath ?? remoteImageUrl,
        'sync_status': 'pending',
      }, user.id);
      await _local.enqueueOp(
        'insert',
        localId,
        ownerId: user.id,
        payload: {
          ..._payloadFor(draft),
          if (remoteImageUrl != null) 'image_url': remoteImageUrl,
          if (localPhotoPath != null) 'local_photo_path': localPhotoPath,
        },
      );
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

    lastWriteWasOffline = false;
    offlineNotifier.value = false;
    try {
      var imageUrl = draft.imageUrl;
      if (draft.imagePath != null) {
        imageUrl = await _uploadImage(client, user.id, draft.imagePath!);
      }
      final payload = {
        ..._payloadFor(draft),
        if (imageUrl != null) 'image_url': imageUrl,
      };
      await client
          .from('pantry_items')
          .update(payload)
          .eq('id', id)
          .eq('user_id', user.id);
    } on Exception catch (e) {
      if (!_isNetworkError(e)) rethrow;
      lastWriteWasOffline = true;
      offlineNotifier.value = true;
      final localPhotoPath = await _persistOfflinePhoto(id, draft.imagePath);
      final remoteImageUrl = _isRemoteUrl(draft.imageUrl)
          ? draft.imageUrl
          : null;
      await _local.upsertCacheRow({
        'id': id,
        ..._payloadFor(draft),
        'image_url': localPhotoPath ?? remoteImageUrl,
        'sync_status': 'pending',
      }, user.id);
      await _local.enqueueOp(
        'update',
        id,
        ownerId: user.id,
        payload: {
          ..._payloadFor(draft),
          if (remoteImageUrl != null) 'image_url': remoteImageUrl,
          if (localPhotoPath != null) 'local_photo_path': localPhotoPath,
        },
      );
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
    offlineNotifier.value = false;
    try {
      await client
          .from('pantry_items')
          .delete()
          .eq('id', id)
          .eq('user_id', user.id);
    } on Exception catch (e) {
      if (!_isNetworkError(e)) rethrow;
      lastWriteWasOffline = true;
      offlineNotifier.value = true;
      await _local.removeCacheRow(id, user.id);
      await _local.enqueueOp('delete', id, ownerId: user.id);
    }
  }
}
