import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/food_categories.dart';
import '../../../core/theme.dart';
import '../models/pantry_item.dart';

class PantryItemTile extends StatelessWidget {
  const PantryItemTile({
    super.key,
    required this.item,
    this.onTap,
    this.onDelete,
  });

  final PantryItem item;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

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

    final spec = FoodCategories.resolve(item.name, item.category);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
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
                      color: spec.tint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: item.imageUrl != null
                        ? (item.imageUrl!.startsWith('http')
                              ? Image.network(
                                  item.imageUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) =>
                                      Icon(spec.icon, color: spec.iconColor),
                                )
                              : Image.file(
                                  File(item.imageUrl!),
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) =>
                                      Icon(spec.icon, color: spec.iconColor),
                                ))
                        : spec.illustration != null
                        ? Image.asset(spec.illustration!, fit: BoxFit.cover)
                        : Icon(spec.icon, color: spec.iconColor),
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
                          '${spec.label}  •  Qty ${item.quantity}',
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
                  if (onDelete != null)
                    PopupMenuButton<String>(
                      tooltip: 'Item actions',
                      onSelected: (action) {
                        if (action == 'delete') onDelete!();
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete item'),
                        ),
                      ],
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
        ),
      ),
    );
  }
}
