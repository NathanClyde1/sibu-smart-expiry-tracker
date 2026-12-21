import 'package:flutter/material.dart';

import '../../../core/notifications/expiry_notification_service.dart';
import '../../../core/widgets/surface_card.dart';
import '../../dashboard/services/pantry_repository.dart';

/// Reminder settings for pantry expiry alerts. The toggles persist locally
/// and control which reminder points get scheduled when items are saved.
class SyncAlertsScreen extends StatefulWidget {
  const SyncAlertsScreen({super.key});

  @override
  State<SyncAlertsScreen> createState() => _SyncAlertsScreenState();
}

class _SyncAlertsScreenState extends State<SyncAlertsScreen> {
  final _notifications = ExpiryNotificationService.instance;

  bool? _threeDays;
  bool? _oneDay;

  @override
  void initState() {
    super.initState();
    _loadToggles();
  }

  Future<void> _loadToggles() async {
    final three = await _notifications.threeDaysEnabled;
    final one = await _notifications.oneDayEnabled;
    if (!mounted) return;
    setState(() {
      _threeDays = three;
      _oneDay = one;
    });
  }

  Future<void> _applyToggles() async {
    await _notifications.setThreeDaysEnabled(_threeDays ?? true);
    await _notifications.setOneDayEnabled(_oneDay ?? true);
    // Turning a reminder point back on reschedules it for every active item.
    if ((_threeDays ?? true) || (_oneDay ?? true)) {
      try {
        final items = await PantryRepository.supabase().fetchItems();
        for (final item in items) {
          await _notifications.scheduleForItem(
            itemId: item.id,
            itemName: item.name,
            expiryDate: item.expiryDate,
          );
        }
      } catch (_) {
        // Offline or fetch failure: items reschedule on next save instead.
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final three = _threeDays;
    final one = _oneDay;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Alerts'),
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          SurfaceCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  value: three ?? true,
                  onChanged: three == null
                      ? null
                      : (value) {
                          setState(() => _threeDays = value);
                          _applyToggles();
                        },
                  activeTrackColor: const Color(0xFF1F7A52),
                  activeColor: Colors.white,
                  inactiveTrackColor: const Color(0xFFE3E9E5),
                  inactiveThumbColor: Colors.white,
                  title: const Text(
                    '3 days before expiry',
                    style: TextStyle(
                      color: Color(0xFF20352A),
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: const Text(
                    'A reminder while there is still time to use it',
                  ),
                ),
                const Divider(height: 1, color: Color(0xFFDFE7E2)),
                SwitchListTile(
                  value: one ?? true,
                  onChanged: one == null
                      ? null
                      : (value) {
                          setState(() => _oneDay = value);
                          _applyToggles();
                        },
                  activeTrackColor: const Color(0xFF1F7A52),
                  activeColor: Colors.white,
                  inactiveTrackColor: const Color(0xFFE3E9E5),
                  inactiveThumbColor: Colors.white,
                  title: const Text(
                    '1 day before expiry',
                    style: TextStyle(
                      color: Color(0xFF20352A),
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: const Text('Last call before it becomes waste'),
                ),
                const Divider(height: 1, color: Color(0xFFDFE7E2)),
                const SwitchListTile(
                  value: false,
                  onChanged: null,
                  activeTrackColor: Color(0xFF1F7A52),
                  activeColor: Colors.white,
                  inactiveTrackColor: Color(0xFFE3E9E5),
                  inactiveThumbColor: Colors.white,
                  title: Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Weekly waste summary',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Color(0xFF20352A),
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      SizedBox(width: 8),
                      _ComingSoonBadge(),
                    ],
                  ),
                  subtitle: Text(
                    'A short digest of what your household throws out',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const _SyncStatusCard(),
          const SizedBox(height: 16),
          Center(
            child: TextButton.icon(
              onPressed: () async {
                final error =
                    await ExpiryNotificationService.instance.showTestNotification();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      error == null
                          ? 'Test reminder scheduled — 10 seconds.'
                          : 'Reminder failed: $error',
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.science_outlined, size: 18),
              label: const Text('Preview a reminder (10s)'),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF5D6F66),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Subtle rounded badge marking a settings row as not yet available.
class _ComingSoonBadge extends StatelessWidget {
  const _ComingSoonBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5EF),
        borderRadius: BorderRadius.circular(999),
      ),
      child: const Text(
        'Coming soon',
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: Color(0xFF5D6F66),
        ),
      ),
    );
  }
}

/// Sync + reminders state note for the signed-in household.
class _SyncStatusCard extends StatelessWidget {
  const _SyncStatusCard();

  @override
  Widget build(BuildContext context) {
    return const SurfaceCard(
      child: Row(
        children: [
          Icon(
            Icons.notifications_active_outlined,
            size: 22,
            color: Color(0xFF1F7A52),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Expiry reminders on',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 2),
                Text(
                  'Reminders are scheduled on this device when you save an item. Pantry data syncs with Supabase.',
                  style: TextStyle(fontSize: 12.5, color: Color(0xFF5D6F66)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
