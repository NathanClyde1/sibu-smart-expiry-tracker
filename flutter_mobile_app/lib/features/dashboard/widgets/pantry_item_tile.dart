import 'package:flutter/material.dart';

import '../models/pantry_item.dart';

class PantryItemTile extends StatelessWidget {
  const PantryItemTile({super.key, required this.item});

  final PantryItem item;

  @override
  Widget build(BuildContext context) {
    final daysLeft = item.daysUntilExpiry;
    // Keep countdown colors aligned with the dashboard design: expired/today
    // is red, 1–3 days is yellow, and 4+ days is green.
    final statusColor = switch (daysLeft) {
      < 0 => const Color(0xFFB3352F),
      0 => const Color(0xFFB3352F),
      <= 3 => const Color(0xFFC08A1E),
      _ => const Color(0xFF1F7A52),
    };
    final expiryLabel = switch (daysLeft) {
      < 0 => 'Expired',
      0 => 'Today',
      1 => '1 day left',
      > 99 => '99+ days left',
      _ => '$daysLeft days left',
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFDFE7E2)),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFFF0F5F1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(_iconForCategory(item.category), color: statusColor),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF20352A),
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${item.category}  •  Qty ${item.quantity}',
                  style: const TextStyle(
                    color: Color(0xFF5D6F66),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: statusColor.withAlpha(22),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              expiryLabel,
              style: TextStyle(
                color: statusColor,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _iconForCategory(String category) {
    return switch (category.toLowerCase()) {
      'produce' || 'fruit' || 'vegetable' => Icons.eco_outlined,
      'dairy' => Icons.local_drink_outlined,
      'bakery' => Icons.bakery_dining_outlined,
      'meat' || 'seafood' => Icons.set_meal_outlined,
      _ => Icons.inventory_2_outlined,
    };
  }
}
