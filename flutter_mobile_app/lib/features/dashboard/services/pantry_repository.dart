import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/manual_pantry_item_draft.dart';
import '../models/pantry_item.dart';

/// Dashboard-owned data access: Supabase reads and writes are scoped to the
/// signed-in user (RLS enforces the same on the server side).
abstract interface class PantryRepository {
  Future<List<PantryItem>> fetchItems();

  Future<void> addItem(ManualPantryItemDraft draft);

  factory PantryRepository.supabase() = _SupabasePantryRepository;
}

class _SupabasePantryRepository implements PantryRepository {
  @override
  Future<List<PantryItem>> fetchItems() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) {
      throw StateError('A signed-in user is required to load pantry items.');
    }

    final rows = await client
        .from('pantry_items')
        .select('id, item_name, expiry_date, category, quantity')
        .eq('user_id', user.id)
        .order('expiry_date');

    return rows.map(PantryItem.fromSupabaseRow).toList(growable: false);
  }

  @override
  Future<void> addItem(ManualPantryItemDraft draft) async {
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

    await client.from('pantry_items').insert({
      'user_id': user.id,
      'item_name': draft.name,
      'category': draft.category,
      'expiry_date': expiryDate,
      'quantity': draft.quantity,
      'status': 'active',
    });
  }
}
