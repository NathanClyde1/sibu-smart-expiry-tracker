import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/food_categories.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/surface_card.dart';
import '../models/pantry_item.dart';
import '../../../core/notifications/expiry_notification_service.dart';
import '../services/pantry_repository.dart';
import '../viewmodels/pantry_view_model.dart';
import '../widgets/add_item_options_sheet.dart';
import 'camera_capture_screen.dart';
import '../widgets/manual_entry_sheet.dart';
import '../widgets/pantry_item_tile.dart';
import '../widgets/pantry_summary_card.dart';

/// Redesigned home dashboard (SibuPantry / Stitch export): green hero with the
/// day's urgency, stat cards, and items grouped into Use today / This week /
/// Fresh. Structure and strings are intentionally data-driven — the same
/// repository contract as before.
class PantryDashboardScreen extends StatefulWidget {
  const PantryDashboardScreen({
    super.key,
    this.supabaseRepository,
    required this.isAuthenticated,
    this.onAddItem,
    this.onOpenAccount,
    this.onOpenAlerts,
    this.onOpenDisposal,
  });

  final PantryRepository? supabaseRepository;
  final bool isAuthenticated;
  final VoidCallback? onAddItem;
  final VoidCallback? onOpenAccount;
  final VoidCallback? onOpenAlerts;
  final VoidCallback? onOpenDisposal;

  @override
  State<PantryDashboardScreen> createState() => _PantryDashboardScreenState();
}

class _PantryDashboardScreenState extends State<PantryDashboardScreen> {
  late final PantryViewModel _viewModel;
  bool _optionsSheetOpen = false;
  bool _manualSheetOpen = false;
  bool _cameraRouteOpen = false;

  @override
  void initState() {
    super.initState();
    _viewModel = PantryViewModel(
      repository: widget.supabaseRepository ?? PantryRepository.supabase(),
      isAuthenticated: widget.isAuthenticated,
    );
  }

  @override
  void didUpdateWidget(covariant PantryDashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isAuthenticated != oldWidget.isAuthenticated) {
      _viewModel.setAuthenticated(widget.isAuthenticated);
    }
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  /// Pull-to-refresh replays offline writes inside the repository and updates
  /// the ViewModel once fresh data is available.
  Future<void> _refreshItems() async {
    try {
      await _viewModel.refresh();
    } catch (_) {
      // Errors are surfaced through the ViewModel's errorMessage state.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: ListenableBuilder(
                listenable: _viewModel,
                builder: (context, _) {
                  if (_viewModel.errorMessage != null &&
                      _viewModel.items.isEmpty) {
                    return _LoadError(
                      message: _viewModel.errorMessage!,
                      onRetry: _viewModel.refresh,
                    );
                  }
                  if (_viewModel.isInitialLoading) {
                    return const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.brandGreen,
                      ),
                    );
                  }

                  return _buildDashboard(_viewModel.items);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.secondaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.eco_outlined, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SIBU DISPOSAL GUIDE',
                  style: TextStyle(
                    color: AppColors.onSurfaceMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'My household',
                  style: TextStyle(
                    color: AppColors.onSurfaceStrong,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          ValueListenableBuilder<bool>(
            valueListenable: PantryRepository.offlineListenable,
            builder: (context, isOffline, _) {
              final synced = widget.isAuthenticated && !isOffline;
              return Tooltip(
                message: !widget.isAuthenticated
                    ? 'Sign in to sync your pantry'
                    : isOffline
                    ? 'Offline — showing locally saved pantry'
                    : 'Pantry synced with Supabase',
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: Center(
                    child: Icon(
                      synced
                          ? Icons.cloud_done_rounded
                          : Icons.cloud_off_outlined,
                      size: 20,
                      color: synced
                          ? AppColors.brandGreen
                          : AppColors.onSurfaceMuted,
                    ),
                  ),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Notifications',
            constraints: const BoxConstraints.tightFor(width: 40, height: 40),
            padding: EdgeInsets.zero,
            onPressed:
                widget.onOpenAlerts ??
                () => _showMessage('Notifications are not connected yet.'),
            icon: const Icon(Icons.notifications_none_rounded),
            color: AppColors.onSurfaceStrong,
          ),
          IconButton(
            tooltip: 'Account',
            constraints: const BoxConstraints.tightFor(width: 40, height: 40),
            padding: EdgeInsets.zero,
            onPressed: widget.onOpenAccount,
            icon: const Icon(
              Icons.person_outline_rounded,
              color: AppColors.onSurfaceStrong,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDashboard(List<PantryItem> items) {
    final useToday = _viewModel.useToday;
    final thisWeek = _viewModel.thisWeek;
    final fresh = _viewModel.fresh;
    final expiringSoon = _viewModel.expiringSoonCount;

    return RefreshIndicator(
      color: AppColors.brandGreen,
      onRefresh: _refreshItems,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        children: [
          _buildHero(),
          const SizedBox(height: 16),
          Row(
            children: [
              PantrySummaryCard(
                title: 'In pantry',
                value: '${items.length}',
                caption: 'currently tracked',
                icon: Icons.inventory_2_outlined,
                color: AppColors.brandGreen,
              ),
              const SizedBox(width: 12),
              PantrySummaryCard(
                title: 'Expiring soon',
                value: '$expiringSoon',
                caption: 'within 3 days',
                icon: Icons.schedule_rounded,
                color: AppColors.warning,
              ),
            ],
          ),
          const SizedBox(height: 24),
          _buildSectionHeader('Use today', useToday.length),
          const SizedBox(height: 10),
          if (useToday.isEmpty)
            _buildEcoTip()
          else
            ...useToday.map(_buildUseTodayTile),
          const SizedBox(height: 20),
          _buildSectionHeader('This week', thisWeek.length),
          const SizedBox(height: 10),
          if (thisWeek.isEmpty)
            const _EmptyNote(text: 'Nothing expiring this week.')
          else
            ...thisWeek.map((item) => _buildCompactRow(item)),
          const SizedBox(height: 20),
          _buildSectionHeader('Fresh', fresh.length),
          const SizedBox(height: 10),
          if (fresh.isEmpty)
            _buildFreshEmptyState()
          else
            ...fresh.map((item) => _buildCompactRow(item)),
        ],
      ),
    );
  }

  Widget _buildHero() {
    final headline = _viewModel.heroHeadline;
    final subtitle = _viewModel.heroSubtitle;

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
      decoration: BoxDecoration(
        color: AppColors.brandGreen,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Today in Sibu',
                      style: TextStyle(
                        color: AppColors.secondaryContainer,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      headline,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppColors.secondaryContainer,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Image.asset(
                'assets/illustrations/basket_greens.png',
                width: 84,
                height: 84,
                fit: BoxFit.contain,
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: widget.onAddItem ?? () => _showAddItemOptions(),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.primary,
                    minimumSize: Size.zero,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22),
                    ),
                  ),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add food'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed:
                      widget.onOpenDisposal ??
                      () => _showMessage(
                        'The disposal guide lives in the next tab.',
                      ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white54),
                    minimumSize: Size.zero,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22),
                    ),
                  ),
                  icon: const Icon(Icons.recycling, size: 18),
                  label: const Text('Disposal'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, int count) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: AppColors.onSurfaceStrong,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (count > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.secondaryContainer,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '$count',
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildFreshEmptyState() {
    return SurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
              color: AppColors.secondaryContainer,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.soup_kitchen_outlined,
              size: 19,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'No long-life items yet',
              style: TextStyle(color: AppColors.onSurfaceMuted, fontSize: 13),
            ),
          ),
          TextButton.icon(
            onPressed: widget.onAddItem ?? () => _showAddItemOptions(),
            icon: const Icon(Icons.add, size: 16),
            label: const Text('Add item'),
            style: TextButton.styleFrom(foregroundColor: AppColors.primary),
          ),
        ],
      ),
    );
  }

  Widget _buildEcoTip() {
    return SurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
              color: AppColors.secondaryContainer,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.lightbulb_outline_rounded,
              size: 19,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Quick tip: Fruit peels and coffee grounds can go straight into home compost.',
              style: TextStyle(
                color: AppColors.onSurfaceMuted,
                fontSize: 13,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUseTodayTile(PantryItem item) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          PantryItemTile(
            item: item,
            onTap: () => _showManualEntry(item: item),
            onDelete: () => _confirmDelete(item),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () => _markUsed(item),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(42),
                  ),
                  child: const Text('Mark used'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed:
                      widget.onOpenDisposal ??
                      () => _showMessage(
                        'The disposal guide lives in the next tab.',
                      ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(42),
                  ),
                  child: const Text('Dispose'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCompactRow(PantryItem item) {
    final daysLeft = item.daysUntilExpiry;
    final (pillColor, pillTextColor) = switch (daysLeft) {
      <= 3 => (AppColors.warningContainer, AppColors.onWarningContainer),
      _ => (AppColors.secondaryContainer, const Color(0xFF183626)),
    };
    final label = switch (daysLeft) {
      1 => '1 day',
      > 99 => '99+ days',
      _ => '$daysLeft days',
    };
    final spec = FoodCategories.resolve(item.name, item.category);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showManualEntry(item: item),
          borderRadius: BorderRadius.circular(16),
          child: SurfaceCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: spec.tint,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: spec.illustration != null
                      ? Image.asset(spec.illustration!, fit: BoxFit.cover)
                      : Icon(spec.icon, size: 20, color: spec.iconColor),
                ),
                const SizedBox(width: 12),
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
                      const SizedBox(height: 2),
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
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: pillColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      color: pillTextColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Item actions',
                  onSelected: (action) {
                    if (action == 'delete') _confirmDelete(item);
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'delete', child: Text('Delete item')),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _markUsed(PantryItem item) async {
    try {
      await _viewModel.deleteItem(item);
      await ExpiryNotificationService.instance.cancelForItem(item.id);
      if (!mounted) return;
      _showMessage('Marked "${item.name}" as used.');
    } catch (e) {
      _showMessage(
        'Could not mark "${item.name}" as used. Check your connection and try again.',
      );
    }
  }

  Future<void> _confirmDelete(PantryItem item) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete pantry item?'),
        content: Text('Delete "${item.name}" from your pantry?'),
        actions: [
          Row(
            children: [
              Expanded(
                child: FilledButton.tonal(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFB3261E),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('Delete'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    if (shouldDelete != true || !mounted) return;

    try {
      await _viewModel.deleteItem(item);
      await ExpiryNotificationService.instance.cancelForItem(item.id);
      if (!mounted) return;
      _showMessage('Deleted "${item.name}".');
    } catch (e) {
      if (!mounted) return;
      _showMessage(
        'Could not delete "${item.name}". Check your connection and try again.',
      );
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _showAddItemOptions() {
    if (_optionsSheetOpen) return;
    _optionsSheetOpen = true;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.background,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => AddItemOptionsSheet(
        onTakePhoto: () {
          Navigator.of(sheetContext).pop();
          _openCamera(fromGallery: false);
        },
        onChooseGallery: () {
          Navigator.of(sheetContext).pop();
          _openCamera(fromGallery: true);
        },
        onManualEntry: () {
          Navigator.of(sheetContext).pop();
          _showManualEntry();
        },
      ),
    ).whenComplete(() => _optionsSheetOpen = false);
  }

  void _openCamera({required bool fromGallery}) {
    if (_cameraRouteOpen) return;
    _cameraRouteOpen = true;
    Navigator.of(context)
        .push<void>(
          MaterialPageRoute(
            builder: (cameraContext) => CameraCaptureScreen(
              fromGallery: fromGallery,
              onClose: () => Navigator.of(cameraContext).pop(),
              onManualEntry: (photo) {
                Navigator.of(cameraContext).pop();
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) _showManualEntry(initialPhoto: photo);
                });
              },
            ),
          ),
        )
        .whenComplete(() => _cameraRouteOpen = false);
  }

  void _showManualEntry({PantryItem? item, XFile? initialPhoto}) {
    if (_manualSheetOpen) return;
    _manualSheetOpen = true;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.background,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => ManualEntrySheet(
        item: item,
        initialPhoto: initialPhoto,
        // The sheet awaits this callback and pops itself once only; errors
        // bubble back to the sheet so it stays open with an inline message.
        onSave: (draft) async {
          final itemId = await _viewModel.saveItem(draft, existing: item);
          await ExpiryNotificationService.instance.scheduleForItem(
            itemId: itemId,
            itemName: draft.name,
            expiryDate: draft.expiryDate,
          );
          if (mounted && PantryRepository.lastWriteWasOfflineFlag) {
            _showMessage('Saved offline — will sync when you are back online.');
          }
        },
      ),
    ).whenComplete(() => _manualSheetOpen = false);
  }
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Text(
        text,
        style: const TextStyle(color: AppColors.onSurfaceMuted, fontSize: 13),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              color: AppColors.overdue,
              size: 38,
            ),
            const SizedBox(height: 12),
            const Text(
              'Could not load pantry items',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.onSurfaceMuted,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
