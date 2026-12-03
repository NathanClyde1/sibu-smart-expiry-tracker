class ManualPantryItemDraft {
  const ManualPantryItemDraft({
    required this.name,
    required this.category,
    required this.quantity,
    required this.purchaseDate,
    required this.expiryDate,
    required this.storageLocation,
  });

  final String name;
  final String category;
  final int quantity;
  final DateTime purchaseDate;
  final DateTime expiryDate;

  /// UI-only until Supabase confirms a storage-location field.
  final String storageLocation;
}
