import 'package:flutter/material.dart';

import '../../../core/widgets/surface_card.dart';
import '../models/inventory_location.dart';

class InventoryScreen extends StatelessWidget {
  const InventoryScreen({
    super.key,
    this.onAddItem,
    this.onOpenAccount,
    this.onOpenAlerts,
  });

  final VoidCallback? onAddItem;
  final VoidCallback? onOpenAccount;
  final VoidCallback? onOpenAlerts;

  // TODO(inventory): Replace these sample locations and counts only after the
  // storage-location schema is agreed; pantry_items currently has no location
  // field. Keep its query/data mapping in dashboard services.
  static const _locations = [
    InventoryLocation(
      name: 'Pantry',
      itemCount: 12,
      icon: Icons.inventory_2_outlined,
    ),
    InventoryLocation(
      name: 'Kitchen',
      itemCount: 7,
      icon: Icons.kitchen_outlined,
    ),
    InventoryLocation(
      name: 'Fridge',
      itemCount: 14,
      icon: Icons.ac_unit_outlined,
    ),
    InventoryLocation(
      name: 'Freezer',
      itemCount: 5,
      icon: Icons.severe_cold_outlined,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final totalItems = _locations.fold<int>(
        0, (total, location) => total + location.itemCount);

    return Scaffold(
      backgroundColor: const Color(0xFFF3F6F4),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Inventory',
                      style: TextStyle(
                        color: Color(0xFF20352A),
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Add food',
                    onPressed: onAddItem,
                    icon: const Icon(Icons.add_circle_outline_rounded),
                  ),
                  IconButton(
                    tooltip: 'Notifications',
                    onPressed: onOpenAlerts,
                    icon: const Icon(Icons.notifications_none_rounded),
                  ),
                  IconButton(
                    tooltip: 'Account',
                    onPressed: onOpenAccount,
                    icon: const Icon(Icons.person_outline_rounded),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  const Text(
                    'Storage locations',
                    style: TextStyle(
                      color: Color(0xFF20352A),
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '$totalItems items across ${_locations.length} locations',
                    style: const TextStyle(
                      color: Color(0xFF5D6F66),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 18),
                  ..._locations.map(
                    (location) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: SurfaceCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: const Color(0xFFE5F1E9),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                location.icon,
                                color: const Color(0xFF1F7A52),
                              ),
                            ),
                            const SizedBox(width: 13),
                            Expanded(
                              child: Text(
                                location.name,
                                style: const TextStyle(
                                  color: Color(0xFF20352A),
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              '${location.itemCount} items',
                              style: const TextStyle(
                                color: Color(0xFF5D6F66),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Center(
                    child: Text(
                      'Sample location counts · not synced',
                      style: TextStyle(
                        color: Color(0xFF5D6F66),
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
