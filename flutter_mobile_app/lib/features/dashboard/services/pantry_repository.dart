import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/pantry_item.dart';

/// Dashboard-owned data access: Supabase reads are scoped to the signed-in user.
/// Add pantry writes here after confirming the deployed schema and RLS policy.
abstract interface class PantryRepository {
  Future<List<PantryItem>> fetchItems();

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
}
