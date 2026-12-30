class PantryItem {
  const PantryItem({
    required this.id,
    required this.name,
    required this.category,
    required this.expiryDate,
    required this.quantity,
    this.imageUrl,
    this.purchaseDate,
    this.storageLocation,
  });

  final String id;
  final String name;
  final String category;
  final DateTime expiryDate;
  final int quantity;
  final String? imageUrl;
  final DateTime? purchaseDate;
  final String? storageLocation;

  int get daysUntilExpiry {
    final today = DateTime.now();
    final expiryDay = DateTime(
      expiryDate.year,
      expiryDate.month,
      expiryDate.day,
    );
    final currentDay = DateTime(today.year, today.month, today.day);
    return expiryDay.difference(currentDay).inDays;
  }

  factory PantryItem.fromSupabaseRow(Map<String, dynamic> row) {
    final rawExpiryDate = row['expiry_date'];
    if (rawExpiryDate is! String) {
      throw const FormatException(
        'Pantry item is missing a valid expiry_date.',
      );
    }

    final rawQuantity = row['quantity'];
    final quantity = rawQuantity is int
        ? rawQuantity
        : int.tryParse(rawQuantity?.toString() ?? '');
    if (quantity == null) {
      throw const FormatException('Pantry item is missing a valid quantity.');
    }

    final rawPurchaseDate = row['purchase_date'];
    final rawLocation = row['storage_location'];

    return PantryItem(
      id: row['id']?.toString() ?? '',
      name: row['item_name']?.toString() ?? 'Unnamed item',
      category: row['category']?.toString() ?? 'Other',
      expiryDate: DateTime.parse(rawExpiryDate),
      quantity: quantity,
      imageUrl: row['image_url']?.toString(),
      purchaseDate: rawPurchaseDate is String
          ? DateTime.tryParse(rawPurchaseDate)
          : null,
      storageLocation: rawLocation is String && rawLocation.isNotEmpty
          ? rawLocation
          : null,
    );
  }
}
