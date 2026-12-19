import 'package:flutter/material.dart';

import '../../../core/widgets/surface_card.dart';

/// Owner: Sync & alerts developer (`feature/sync-alerts-*`).
///
/// TODO(alerts): schedule local notifications 3 days and 1 day before
/// `pantry_items.expiry_date`, persist the toggles locally, and show real sync
/// state instead of the placeholder text. Keep the class name and const
/// constructor.
class SyncAlertsScreen extends StatelessWidget {
  const SyncAlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Alerts'),
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: const [
          SurfaceCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  value: true,
                  onChanged: null,
                  activeTrackColor: Color(0xFF1F7A52),
                  activeColor: Colors.white,
                  inactiveTrackColor: Color(0xFFE3E9E5),
                  inactiveThumbColor: Colors.white,
                  title: Text(
                    '3 days before expiry',
                    style: TextStyle(
                      color: Color(0xFF20352A),
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text('A reminder while there is still time to cook it'),
                ),
                Divider(height: 1, color: Color(0xFFDFE7E2)),
                SwitchListTile(
                  value: true,
                  onChanged: null,
                  activeTrackColor: Color(0xFF1F7A52),
                  activeColor: Colors.white,
                  inactiveTrackColor: Color(0xFFE3E9E5),
                  inactiveThumbColor: Colors.white,
                  title: Text(
                    '1 day before expiry',
                    style: TextStyle(
                      color: Color(0xFF20352A),
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text('Last call before it becomes waste'),
                ),
                Divider(height: 1, color: Color(0xFFDFE7E2)),
                SwitchListTile(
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
                  subtitle: Text('A short digest of what your household throws out'),
                ),
              ],
            ),
          ),
          SizedBox(height: 16),
          _SyncStatusCard(),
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
        color: Color(0xFFF1F5EF),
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

/// Sync state note: pantry data syncs with Supabase; reminder schedules
/// themselves are stored locally until background refresh lands.
class _SyncStatusCard extends StatelessWidget {
  const _SyncStatusCard();

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              color: Color(0xFFE6F2EB),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.cloud_done_rounded,
              size: 20,
              color: Color(0xFF1F7A52),
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cloud sync: Connected',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 2),
                Text(
                  'Your pantry syncs with Supabase. Reminder schedules are stored on this device.',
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
