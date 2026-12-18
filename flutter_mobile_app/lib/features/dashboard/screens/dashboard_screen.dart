
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/pantry_repository.dart';
import 'pantry_dashboard_screen.dart';

/// Owner: Dashboard developer (`feature/dashboard-*`).
///
/// TODO(pantry): Pantry UI and data access belong in this feature. The Supabase
/// read for `item_name`, `expiry_date`, `category`, and `quantity` is in
/// `services/pantry_repository.dart` and must remain scoped to the signed-in
/// user's `user_id`. The source is selected from the current auth session.
/// Keep this class name and const constructor for the shell.
/// Optional account/alerts callbacks are routing hooks only; their screens stay
/// owned by `features/auth/` and `features/sync_alerts/`, wired by `features/shell/`.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    this.supabaseRepository,
    this.isAuthenticated,
    this.onAddItem,
    this.onOpenAccount,
    this.onOpenAlerts,
    this.onOpenDisposal,
  });

  final PantryRepository? supabaseRepository;

  /// Overrides session detection for tests or an embedding host.
  final bool? isAuthenticated;
  final VoidCallback? onAddItem;
  final VoidCallback? onOpenAccount;
  final VoidCallback? onOpenAlerts;
  final VoidCallback? onOpenDisposal;

  @override
  Widget build(BuildContext context) {
    final isAuthenticated = this.isAuthenticated ??
        Supabase.instance.client.auth.currentUser != null;

    return PantryDashboardScreen(
      supabaseRepository: supabaseRepository,
      isAuthenticated: isAuthenticated,
      onAddItem: onAddItem,
      onOpenAccount: onOpenAccount,
      onOpenAlerts: onOpenAlerts,
      onOpenDisposal: onOpenDisposal,
    );
  }
}
