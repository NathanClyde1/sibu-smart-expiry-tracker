import 'package:flutter/material.dart';

import '../models/pantry_item.dart';
import '../services/pantry_repository.dart';
import 'camera_capture_screen.dart';
import '../widgets/add_item_options_sheet.dart';
import '../widgets/manual_entry_sheet.dart';
import '../widgets/pantry_item_tile.dart';
import '../widgets/pantry_summary_card.dart';

class PantryDashboardScreen extends StatefulWidget {
  const PantryDashboardScreen({
    super.key,
    this.supabaseRepository,
    required this.isAuthenticated,
    this.onAddItem,
    this.onOpenAccount,
    this.onOpenAlerts,
  });

  final PantryRepository? supabaseRepository;
  final bool isAuthenticated;
  final VoidCallback? onAddItem;
  final VoidCallback? onOpenAccount;
  final VoidCallback? onOpenAlerts;

  @override
  State<PantryDashboardScreen> createState() => _PantryDashboardScreenState();
}

class _PantryDashboardScreenState extends State<PantryDashboardScreen> {
  late Future<List<PantryItem>> _itemsFuture;
  String _selectedCategory = 'All';

  @override
  void initState() {
    super.initState();
    _itemsFuture = _fetchItems();
  }

  @override
  void didUpdateWidget(covariant PantryDashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isAuthenticated != oldWidget.isAuthenticated) {
      _selectedCategory = 'All';
      _itemsFuture = _fetchItems();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F6F4),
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
                        color: Color(0xFF1F7A52),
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
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFF1F7A52),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(28),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.eco_outlined,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SIBU DISPOSAL GUIDE',
                    style: TextStyle(
                      color: Color(0xFFC8EBD3),
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'My household',
                    style: TextStyle(
                      color: Colors.white,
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
              color: Colors.white,
            ),
            IconButton(
              tooltip: 'Account',
              onPressed: widget.onOpenAccount,
              icon: const Icon(
                Icons.person_outline_rounded,
                color: Colors.white,
              ),
            ),
          ],
        ),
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
          border: Border.all(color: const Color(0xFFDFE7E2)),
        ),
        child: Row(
          children: [
            Icon(
              widget.isAuthenticated
                  ? Icons.cloud_outlined
                  : Icons.lock_outline_rounded,
              color: widget.isAuthenticated
                  ? const Color(0xFF1F7A52)
                  : const Color(0xFFC08A1E),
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
                      color: Color(0xFF20352A),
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
                      color: Color(0xFF5D6F66),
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
    final expiringSoon = items.where((item) {
      final days = item.daysUntilExpiry;
      return days >= 0 && days <= 3;
    }).length;
    final categories = <String>[
      'All',
      ...(items.map((item) => item.category).toSet().toList()..sort()),
    ];
    final visibleItems = _selectedCategory == 'All'
        ? items
        : items.where((item) => item.category == _selectedCategory).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        const Text(
          'Good morning,',
          style: TextStyle(color: Color(0xFF5D6F66), fontSize: 14),
        ),
        const SizedBox(height: 3),
        const Text(
          'Your pantry',
          style: TextStyle(
            color: Color(0xFF20352A),
            fontSize: 28,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 17),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF1F7A52), Color(0xFF155D3D)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF1F7A52).withAlpha(35),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Stay ahead of waste',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      expiringSoon == 0
                          ? 'Nothing expires in the next 3 days'
                          : '$expiringSoon ${expiringSoon == 1 ? 'item' : 'items'} expiring in 3 days',
                      style: const TextStyle(
                        color: Color(0xFFD8EBDD),
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(28),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.notifications_active_outlined,
                  color: Colors.white,
                  size: 25,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            PantrySummaryCard(
              title: 'Pantry items',
              value: '${items.length}',
              caption: 'currently tracked',
              icon: Icons.inventory_2_outlined,
              color: const Color(0xFF1F7A52),
            ),
            const SizedBox(width: 12),
            PantrySummaryCard(
              title: 'Expiring soon',
              value: '$expiringSoon',
              caption: 'within 3 days',
              icon: Icons.schedule_rounded,
              color: const Color(0xFFC08A1E),
            ),
          ],
        ),
        const SizedBox(height: 25),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Your items',
                style: TextStyle(
                  color: Color(0xFF20352A),
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: widget.onAddItem ?? _showAddItemOptions,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add item'),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF1F7A52),
                textStyle: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: categories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final category = categories[index];
              return ChoiceChip(
                label: Text(category),
                selected: category == _selectedCategory,
                onSelected: (selected) {
                  if (selected) setState(() => _selectedCategory = category);
                },
                selectedColor: const Color(0xFF1F7A52),
                backgroundColor: Colors.white,
                labelStyle: TextStyle(
                  color: category == _selectedCategory
                      ? Colors.white
                      : const Color(0xFF5D6F66),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
                side: BorderSide(
                  color: category == _selectedCategory
                      ? const Color(0xFF1F7A52)
                      : const Color(0xFFDFE7E2),
                ),
                showCheckmark: false,
                padding: const EdgeInsets.symmetric(horizontal: 5),
              );
            },
          ),
        ),
        const SizedBox(height: 13),
        if (visibleItems.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 30),
            child: Text(
              'No pantry items found in this category.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF5D6F66)),
            ),
          )
        else
          ...visibleItems.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: PantryItemTile(item: item),
            ),
          ),
      ],
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _showAddItemOptions() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFFF3F6F4),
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
      backgroundColor: const Color(0xFFF3F6F4),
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
              color: Color(0xFFB3352F),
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
              style: const TextStyle(color: Color(0xFF5D6F66), fontSize: 12),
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
