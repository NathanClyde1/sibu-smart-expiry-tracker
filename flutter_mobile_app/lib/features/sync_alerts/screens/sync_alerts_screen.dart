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
  bool _notificationsAllowed = true;
  bool _requestingPermission = false;
  List<_ReminderPreview> _upcoming = const [];

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  Future<void> _loadInitial() async {
    await _loadToggles();
    await Future.wait([_refreshPermission(), _reloadUpcoming()]);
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

  Future<void> _refreshPermission() async {
    final allowed = await _notifications.areNotificationsAllowed();
    if (!mounted) return;
    setState(() => _notificationsAllowed = allowed);
  }

  Future<void> _applyToggles() async {
    final threeOn = _threeDays ?? true;
    final oneOn = _oneDay ?? true;
    await _notifications.setThreeDaysEnabled(threeOn);
    await _notifications.setOneDayEnabled(oneOn);
    // With both switches off, cancel every queued alarm so previously
    // scheduled reminders cannot still fire.
    if (!threeOn && !oneOn) {
      await _notifications.cancelAll();
      return;
    }
    // Turning a reminder point on/off reschedules for every active item (the
    // service cancels each item's old alarms before scheduling enabled ones).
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

  Future<void> _reloadUpcoming() async {
    final threeOn = _threeDays ?? true;
    final oneOn = _oneDay ?? true;
    if (!threeOn && !oneOn) {
      if (mounted) setState(() => _upcoming = const []);
      return;
    }
    List<_ReminderPreview> previews = const [];
    try {
      final items = await PantryRepository.supabase().fetchItems();
      final now = DateTime.now();
      final list = <_ReminderPreview>[];
      for (final item in items) {
        for (final daysBefore in [if (threeOn) 3, if (oneOn) 1]) {
          final expiryDay = DateTime(
            item.expiryDate.year,
            item.expiryDate.month,
            item.expiryDate.day,
          );
          final at = expiryDay
              .subtract(Duration(days: daysBefore))
              .add(const Duration(hours: 9));
          if (at.isAfter(now)) {
            list.add(
              _ReminderPreview(
                itemName: item.name,
                daysBefore: daysBefore,
                at: at,
              ),
            );
          }
        }
      }
      list.sort((a, b) => a.at.compareTo(b.at));
      previews = list.take(3).toList();
    } catch (_) {
      // Offline/fetch error: keep the card's empty state rather than blocking UI.
    }
    if (mounted) setState(() => _upcoming = previews);
  }

  Future<void> _requestPermission() async {
    if (_requestingPermission) return;
    setState(() => _requestingPermission = true);
    final allowed = await _notifications.requestNotificationsPermission();
    if (!mounted) return;
    setState(() {
      _notificationsAllowed = allowed;
      _requestingPermission = false;
    });
    if (!allowed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enable notifications for Keep & Clear in system settings to receive reminders.',
          ),
        ),
      );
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
                      : (value) async {
                          setState(() => _threeDays = value);
                          await _applyToggles();
                          await _reloadUpcoming();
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
                      : (value) async {
                          setState(() => _oneDay = value);
                          await _applyToggles();
                          await _reloadUpcoming();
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
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildPermissionCard(),
          const SizedBox(height: 16),
          _buildUpcomingCard(),
          const SizedBox(height: 16),
          Center(
            child: TextButton.icon(
              onPressed: () async {
                final error = await ExpiryNotificationService.instance
                    .showTestNotification();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      error == null
                          ? 'Showing a sample reminder now.'
                          : 'Reminder failed: $error',
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.science_outlined, size: 18),
              label: const Text('Preview a reminder'),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF5D6F66),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionCard() {
    final allowed = _notificationsAllowed;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: allowed
                      ? const Color(0xFFE8F3EC)
                      : const Color(0xFFFFF3E0),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  allowed
                      ? Icons.notifications_active_outlined
                      : Icons.notifications_off_outlined,
                  size: 20,
                  color: allowed
                      ? const Color(0xFF1F7A52)
                      : const Color(0xFF9A5B13),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      allowed ? 'Device alerts enabled' : 'Device alerts blocked',
                      style: const TextStyle(
                        color: Color(0xFF20352A),
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      allowed
                          ? 'Reminders arrive on this device at 09:00.'
                          : 'Android is currently blocking notifications for this app.',
                      style: const TextStyle(
                        color: Color(0xFF5D6F66),
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!allowed) ...[
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: _requestingPermission ? null : _requestPermission,
              icon: const Icon(Icons.notifications_outlined, size: 18),
              label: Text(
                _requestingPermission ? 'Requesting...' : 'Enable notifications',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildUpcomingCard() {
    final anyOn = (_threeDays ?? true) || (_oneDay ?? true);
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.schedule_outlined, size: 20, color: Color(0xFF1F7A52)),
              SizedBox(width: 8),
              Text(
                'Next scheduled reminders',
                style: TextStyle(
                  color: Color(0xFF20352A),
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (!anyOn)
            const Text(
              'Both reminder types are off. Turn either switch on to schedule expiry alerts.',
              style: TextStyle(color: Color(0xFF5D6F66), fontSize: 12.5),
            )
          else if (_upcoming.isEmpty)
            const Text(
              'No upcoming reminders in the next few days — new items you save with later expiry dates will appear here.',
              style: TextStyle(color: Color(0xFF5D6F66), fontSize: 12.5),
            )
          else
            for (var i = 0; i < _upcoming.length; i++) ...[
              if (i > 0) const Divider(height: 14, color: Color(0xFFF0F3F1)),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _upcoming[i].itemName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF20352A),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _upcoming[i].label,
                    style: const TextStyle(
                      color: Color(0xFF5D6F66),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
        ],
      ),
    );
  }
}

class _ReminderPreview {
  const _ReminderPreview({
    required this.itemName,
    required this.daysBefore,
    required this.at,
  });

  final String itemName;
  final int daysBefore;
  final DateTime at;

  String get label {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${daysBefore}d · ${two(at.day)}/${two(at.month)} ${two(at.hour)}:${two(at.minute)}';
  }
}
