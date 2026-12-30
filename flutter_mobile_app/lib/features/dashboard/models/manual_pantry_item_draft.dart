class ManualPantryItemDraft {
  const ManualPantryItemDraft({
    required this.name,
    required this.category,
    required this.quantity,
    required this.purchaseDate,
    required this.expiryDate,
    required this.storageLocation,
    this.imagePath,
    this.imageUrl,
  });

  final String name;
  final String category;
  final int quantity;
  final DateTime purchaseDate;
  final DateTime expiryDate;

  /// Where the food is stored (Pantry / Kitchen / Fridge / Freezer).
  final String storageLocation;

  /// Local photo (from camera/gallery) to upload when the item is saved.
  final String? imagePath;

  /// Existing remote photo already attached to this item (edit flow).
  final String? imageUrl;
}
