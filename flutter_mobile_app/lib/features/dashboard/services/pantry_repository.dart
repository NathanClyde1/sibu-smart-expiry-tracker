import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/pantry_item.dart';

/// Dashboard-owned data access: preview items are local; Supabase is read-only.
/// Add pantry writes here after confirming the deployed schema and RLS policy.
abstract interface class PantryRepository {
  Future<List<PantryItem>> fetchItems();

  factory PantryRepository.preview() = _PreviewPantryRepository;
  factory PantryRepository.supabase() = _SupabasePantryRepository;
}

class _PreviewPantryRepository implements PantryRepository {
  @override
  Future<List<PantryItem>> fetchItems() async {
    final today = DateTime.now();
    return [
      PantryItem(
        id: 'preview-1',
        name: 'Avocado',
        category: 'Produce',
        expiryDate: DateTime(today.year, today.month, today.day + 1),
        quantity: 2,
      ),
      PantryItem(
        id: 'preview-2',
        name: 'Fresh milk',
        category: 'Dairy',
        expiryDate: DateTime(today.year, today.month, today.day + 3),
        quantity: 1,
      ),
      PantryItem(
        id: 'preview-3',
        name: 'Brown bread',
        category: 'Bakery',
        expiryDate: DateTime(today.year, today.month, today.day + 5),
        quantity: 1,
      ),
    ];
  }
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
