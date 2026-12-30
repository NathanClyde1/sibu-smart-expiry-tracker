import 'package:flutter_test/flutter_test.dart';
import 'package:smart_expiry_guide/features/dashboard/models/pantry_item.dart';

void main() {
  test('fromSupabaseRow parses purchase_date and storage_location', () {
    final item = PantryItem.fromSupabaseRow({
      'id': 'abc',
      'item_name': 'Chicken',
      'category': 'Meat',
      'expiry_date': '2027-01-10',
      'purchase_date': '2027-01-03',
      'storage_location': 'Freezer',
      'quantity': 2,
      'image_url': null,
    });

    expect(item.purchaseDate, DateTime(2027, 1, 3));
    expect(item.storageLocation, 'Freezer');
  });

  test('fromSupabaseRow tolerates missing or null optional fields', () {
    final item = PantryItem.fromSupabaseRow({
      'id': 'abc',
      'item_name': 'Rice',
      'category': 'Pantry',
      'expiry_date': '2027-05-01',
      'quantity': 1,
    });

    expect(item.purchaseDate, isNull);
    expect(item.storageLocation, isNull);
  });
}
