import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../models/pantry_item.dart';

class PantryItemTile extends StatelessWidget {
  const PantryItemTile({super.key, required this.item});

  final PantryItem item;

  @override
  Widget build(BuildContext context) {
    final daysLeft = item.daysUntilExpiry;
    // Design-system status roles: overdue/today is terracotta red, 1–3 days is
    // warm amber, 4+ days is brand green — always paired with a filled badge
    // and a freshness bar so the cue works without colour alone.
    final (statusColor, badgeColor, badgeTextColor) = switch (daysLeft) {
      < 0 || 0 => (
        AppColors.overdue,
        AppColors.overdueContainer,
        AppColors.onOverdueContainer,
      ),
      <= 3 => (
        AppColors.warning,
        AppColors.warningContainer,
        AppColors.onWarningContainer,
      ),
      _ => (
        AppColors.brandGreen,
        AppColors.secondaryContainer,
        const Color(0xFF183626),
      ),
    };
    final expiryLabel = switch (daysLeft) {
      < 0 => 'Expired',
      0 => 'Today',
      1 => '1 day left',
      > 99 => '99+ days left',
      _ => '$daysLeft days left',
    };
    // Freshness bar: full bar at 14+ days, draining towards red as expiry nears.
    final freshness = daysLeft.clamp(0, 14) / 14.0;

    final illustration = illustrationFor(item.name, item.category);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F5F1),
                  borderRadius: BorderRadius.circular(12),
                ),
                clipBehavior: Clip.antiAlias,
                child: illustration != null
                    ? Image.asset(illustration, fit: BoxFit.cover)
                    : Icon(
                        _iconForCategory(item.category),
                        color: statusColor,
                      ),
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
                        color: AppColors.onSurfaceStrong,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${item.category}  •  Qty ${item.quantity}',
                      style: const TextStyle(
                        color: AppColors.onSurfaceMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: badgeColor,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  expiryLabel,
                  style: TextStyle(
                    color: badgeTextColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: freshness,
              minHeight: 4,
              color: statusColor,
              backgroundColor: AppColors.surfaceContainer,
            ),
          ),
        ],
      ),
    );
  }

  /// Design-export illustration for a food item, or null to fall back to the
  /// category icon. Matched on the item name first, then its category.
  static String? illustrationFor(String name, String category) {
    final n = name.toLowerCase();
    final c = category.toLowerCase();
    if (n.contains('apple') ||
        n.contains('pear') ||
        n.contains('orange') ||
        n.contains('grape') ||
        n.contains('mango') ||
        n.contains('watermelon')) {
      return 'assets/illustrations/fruit.png';
    }
    if (n.contains('milk') ||
        n.contains('santan') ||
        n.contains('juice') ||
        n.contains('drink') ||
        n.contains('tea') ||
        n.contains('coffee') ||
        n.contains('yogurt') ||
        n.contains('cheese') ||
        c == 'dairy' ||
        c.contains('dairy')) {
      return 'assets/illustrations/dairy.png';
    }
    if (n.contains('bread') ||
        n.contains('bun') ||
        n.contains('toast') ||
        n.contains('cake') ||
        n.contains('croissant') ||
        c.contains('bakery')) {
      return 'assets/illustrations/bakery.png';
    }
    if (n.contains('egg')) {
      return 'assets/illustrations/eggs.png';
    }
    if (n.contains('laksa') ||
        n.contains('paste') ||
        n.contains('sauce') ||
        n.contains('sambal') ||
        n.contains('curry') ||
        n.contains('jam') ||
        n.contains('honey')) {
      return 'assets/illustrations/paste_jar.png';
    }
    if (n.contains('kangkung') ||
        n.contains('veg') ||
        n.contains('spinach') ||
        n.contains('green') ||
        n.contains('leaf') ||
        n.contains('herb') ||
        n.contains('salad') ||
        n.contains('banana') ||
        n.contains('fruit') ||
        c.contains('produce') ||
        c.contains('fruit') ||
        c.contains('vegetable')) {
      return 'assets/illustrations/greens.png';
    }
    return null;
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
