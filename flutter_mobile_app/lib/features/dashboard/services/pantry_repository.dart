import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/manual_pantry_item_draft.dart';
import '../models/pantry_item.dart';

/// Dashboard-owned data access: Supabase reads and writes are scoped to the
/// signed-in user (RLS enforces the same on the server side).
abstract interface class PantryRepository {
  Future<List<PantryItem>> fetchItems();

  /// Returns the id of the newly created item.
  Future<String> addItem(ManualPantryItemDraft draft);

  Future<void> updateItem(String id, ManualPantryItemDraft draft);

  Future<void> deleteItem(String id);

  factory PantryRepository.supabase() = _SupabasePantryRepository;
}

/// Items expired for longer than this many days are archived (status set to
/// 'expired') instead of being shown in the pantry. The rows stay in the
/// database so the household keeps its history and can still edit or delete
/// them later.
const int archiveGraceDays = 3;

class _SupabasePantryRepository implements PantryRepository {
  @override
  Future<List<PantryItem>> fetchItems() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) {
      throw StateError('A signed-in user is required to load pantry items.');
    }

    try {
      await _archiveExpiredItems(client, user.id);
    } catch (_) {
      // A failed sweep must not block loading the pantry; it retries next time.
    }

    final rows = await client
        .from('pantry_items')
        .select('id, item_name, expiry_date, category, quantity')
        .eq('user_id', user.id)
        .eq('status', 'active')
        .order('expiry_date');

    return rows.map(PantryItem.fromSupabaseRow).toList(growable: false);
  }

  Future<void> _archiveExpiredItems(
    SupabaseClient client,
    String userId,
  ) async {
    final cutoff = DateTime.now().subtract(
      const Duration(days: archiveGraceDays),
    );
    final cutoffDate =
        '${cutoff.year.toString().padLeft(4, '0')}-'
        '${cutoff.month.toString().padLeft(2, '0')}-'
        '${cutoff.day.toString().padLeft(2, '0')}';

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

    final expiry = draft.expiryDate;
    final expiryDate =
        '${expiry.year.toString().padLeft(4, '0')}-'
        '${expiry.month.toString().padLeft(2, '0')}-'
        '${expiry.day.toString().padLeft(2, '0')}';

    final row = await client
        .from('pantry_items')
        .insert({
          'user_id': user.id,
          'item_name': draft.name,
          'category': draft.category,
          'expiry_date': expiryDate,
          'quantity': draft.quantity,
          'status': 'active',
        })
        .select('id')
        .single();
    return row['id'] as String;
  }

  @override
  Future<void> updateItem(String id, ManualPantryItemDraft draft) async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) {
      throw StateError('A signed-in user is required to modify pantry items.');
    }

    final expiry = draft.expiryDate;
    final expiryDate =
        '${expiry.year.toString().padLeft(4, '0')}-'
        '${expiry.month.toString().padLeft(2, '0')}-'
        '${expiry.day.toString().padLeft(2, '0')}';

    await client
        .from('pantry_items')
        .update({
          'item_name': draft.name,
          'category': draft.category,
          'expiry_date': expiryDate,
          'quantity': draft.quantity,
        })
        .eq('id', id)
        .eq('user_id', user.id);
  }

  @override
  Future<void> deleteItem(String id) async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) {
      throw StateError('A signed-in user is required to modify pantry items.');
    }
    await client
        .from('pantry_items')
        .delete()
        .eq('id', id)
        .eq('user_id', user.id);
  }
}
