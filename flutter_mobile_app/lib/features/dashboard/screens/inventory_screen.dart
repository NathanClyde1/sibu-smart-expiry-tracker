import 'package:flutter/material.dart';

import '../../../core/widgets/surface_card.dart';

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

  @override
  Widget build(BuildContext context) {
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
                  const SizedBox(height: 12),
                  SurfaceCard(
                    child: Column(
                      children: [
                        const Icon(
                          Icons.inventory_2_outlined,
                          size: 36,
                          color: Color(0xFF1F7A52),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Storage locations are not available yet',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Your pantry database does not currently store location data.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.5,
                            color: Color(0xFF5D6F66),
                          ),
                        ),
                      ],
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
