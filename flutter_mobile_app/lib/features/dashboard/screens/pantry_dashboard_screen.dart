import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/surface_card.dart';
import '../models/pantry_item.dart';
import '../services/pantry_repository.dart';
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
  late Future<List<PantryItem>> _itemsFuture;

  @override
  void initState() {
    super.initState();
    _itemsFuture = _fetchItems();
  }

  @override
  void didUpdateWidget(covariant PantryDashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isAuthenticated != oldWidget.isAuthenticated) {
      _itemsFuture = _fetchItems();
    }
  }

  Future<List<PantryItem>> _fetchItems() {
    if (!widget.isAuthenticated) {
      return Future.error(StateError('Sign in to view your pantry items.'));
    }

    final repository = widget.supabaseRepository ?? PantryRepository.supabase();
    return repository.fetchItems();
  }

  void _reloadItems() {
    setState(() => _itemsFuture = _fetchItems());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            _buildDataSourceStatus(),
            Expanded(
              child: FutureBuilder<List<PantryItem>>(
                future: _itemsFuture,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return _LoadError(
                      message: snapshot.error.toString(),
                      onRetry: _reloadItems,
                    );
                  }
                  if (!snapshot.hasData) {
                    return const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.brandGreen,
                      ),
                    );
                  }

                  return _buildDashboard(snapshot.data!);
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
      padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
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
          IconButton(
            tooltip: 'Notifications',
            onPressed:
                widget.onOpenAlerts ??
                () => _showMessage('Notifications are not connected yet.'),
            icon: const Icon(Icons.notifications_none_rounded),
            color: AppColors.onSurfaceStrong,
          ),
          IconButton(
            tooltip: 'Account',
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

  Widget _buildDataSourceStatus() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.outlineVariant),
        ),
        child: Row(
          children: [
            Icon(
              widget.isAuthenticated
                  ? Icons.cloud_outlined
                  : Icons.lock_outline_rounded,
              color: widget.isAuthenticated
                  ? AppColors.brandGreen
                  : AppColors.warning,
              size: 21,
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.isAuthenticated
                        ? 'Account pantry'
                        : 'Sign in required',
                    style: const TextStyle(
                      color: AppColors.onSurfaceStrong,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.isAuthenticated
                        ? 'Reading your Supabase pantry'
                        : 'Sign in to view your saved pantry items',
                    style: const TextStyle(
                      color: AppColors.onSurfaceMuted,
                      fontSize: 11,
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

  Widget _buildDashboard(List<PantryItem> items) {
    final useToday = items.where((item) => item.daysUntilExpiry <= 0).toList();
    final thisWeek = items
        .where((item) => item.daysUntilExpiry >= 1 && item.daysUntilExpiry <= 7)
        .toList();
    final fresh = items.where((item) => item.daysUntilExpiry > 7).toList();
    final expiringSoon = items
        .where((item) => item.daysUntilExpiry >= 0 && item.daysUntilExpiry <= 3)
        .length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      children: [
        _buildHero(items),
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
          const _EmptyNote(text: 'All clear for today — nothing is about to spoil.')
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
          const _EmptyNote(text: 'No long-life items tracked yet.')
        else
          ...fresh.map((item) => _buildCompactRow(item)),
      ],
    );
  }

  Widget _buildHero(List<PantryItem> items) {
    final useToday = items.where((item) => item.daysUntilExpiry <= 0).toList();
    final soon = items
        .where((item) => item.daysUntilExpiry >= 1 && item.daysUntilExpiry <= 3)
        .toList();

    final (headline, subtitle) = useToday.isNotEmpty
        ? (
            '${useToday.length} ${useToday.length == 1 ? 'item' : 'items'} to use today',
            'Use ${useToday.first.name} first.',
          )
        : soon.isNotEmpty
        ? (
            '${soon.length} ${soon.length == 1 ? 'item' : 'items'} expiring soon',
            '${soon.first.name} goes first — within ${soon.first.daysUntilExpiry} day${soon.first.daysUntilExpiry == 1 ? '' : 's'}.',
          )
        : ('All clear for today', 'Nothing is about to spoil. Nice one.');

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
                  onPressed:
                      widget.onAddItem ??
                      () => _showAddItemOptions(),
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

  Widget _buildUseTodayTile(PantryItem item) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          PantryItemTile(item: item),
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
    final illustration = PantryItemTile.illustrationFor(
      item.name,
      item.category,
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFFF0F5F1),
                borderRadius: BorderRadius.circular(10),
              ),
              clipBehavior: Clip.antiAlias,
              child: illustration != null
                  ? Image.asset(illustration, fit: BoxFit.cover)
                  : Icon(
                      _rowIconForCategory(item.category),
                      size: 20,
                      color: AppColors.brandGreen,
                    ),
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
                    '${item.category}  •  Qty ${item.quantity}',
                    style: const TextStyle(
                      color: AppColors.onSurfaceMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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
          ],
        ),
      ),
    );
  }

  IconData _rowIconForCategory(String category) {
    return switch (category.toLowerCase()) {
      'produce' || 'fruit' || 'vegetable' => Icons.eco_outlined,
      'dairy' => Icons.local_drink_outlined,
      'bakery' => Icons.bakery_dining_outlined,
      'meat' || 'seafood' => Icons.set_meal_outlined,
      _ => Icons.inventory_2_outlined,
    };
  }

  Future<void> _markUsed(PantryItem item) async {
    try {
      final repository =
          widget.supabaseRepository ?? PantryRepository.supabase();
      await repository.deleteItem(item.id);
      _reloadItems();
      _showMessage('Marked "${item.name}" as used.');
    } catch (e) {
      _showMessage('Could not mark "${item.name}" as used. Check your connection and try again.');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _showAddItemOptions() {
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
    );
  }

  void _openCamera({required bool fromGallery}) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (cameraContext) => CameraCaptureScreen(
          fromGallery: fromGallery,
          onClose: () => Navigator.of(cameraContext).pop(),
          onManualEntry: () {
            Navigator.of(cameraContext).pop();
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _showManualEntry();
            });
          },
        ),
      ),
    );
  }

  void _showManualEntry() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.background,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => ManualEntrySheet(
        onSave: (draft) async {
          try {
            final repository =
                widget.supabaseRepository ?? PantryRepository.supabase();
            await repository.addItem(draft);
          } catch (e) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Could not save item: $e')),
            );
            return;
          }
          if (!mounted) return;
          Navigator.of(context).pop();
          _reloadItems();
        },
      ),
    );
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
