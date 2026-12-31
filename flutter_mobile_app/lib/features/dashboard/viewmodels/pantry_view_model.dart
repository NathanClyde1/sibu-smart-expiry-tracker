import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/manual_pantry_item_draft.dart';
import '../models/pantry_item.dart';
import '../services/pantry_repository.dart';

/// ViewModel for the reactive pantry dashboard (MVVM).
///
/// Holds UI state (items, loading flag, error message) and derived dashboard
/// data (urgency groups, summary counts, hero copy). The View listens via
/// [ListenableBuilder] and rebuilds on [notifyListeners]; all data access and
/// offline/SQLite sync details stay behind [PantryRepository].
class PantryViewModel extends ChangeNotifier {
  PantryViewModel({
    required PantryRepository repository,
    required bool isAuthenticated,
  }) : _repository = repository,
       _isAuthenticated = isAuthenticated {
    unawaited(_load(initial: true));
  }

  final PantryRepository _repository;
  bool _isAuthenticated;
  bool _disposed = false;
  int _requestGeneration = 0;

  List<PantryItem> _items = const [];
  bool _isLoading = true;
  String? _errorMessage;

  List<PantryItem> get items => List.unmodifiable(_items);
  bool get isLoading => _isLoading;
  bool get isInitialLoading =>
      _isLoading && _items.isEmpty && _errorMessage == null;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _isAuthenticated;

  /// Items expiring today or already overdue (daysUntilExpiry <= 0).
  List<PantryItem> get useToday =>
      _items.where((item) => item.daysUntilExpiry <= 0).toList();

  /// Items expiring in 1–7 days.
  List<PantryItem> get thisWeek => _items
      .where((item) => item.daysUntilExpiry >= 1 && item.daysUntilExpiry <= 7)
      .toList();

  /// Items expiring in more than 7 days.
  List<PantryItem> get fresh =>
      _items.where((item) => item.daysUntilExpiry > 7).toList();

  /// Items expiring from today up to 3 days from now (0..3 days).
  int get expiringSoonCount => _items
      .where((item) => item.daysUntilExpiry >= 0 && item.daysUntilExpiry <= 3)
      .length;

  String get heroHeadline {
    final dueNow = useToday;
    if (dueNow.isNotEmpty) {
      return '${dueNow.length} ${dueNow.length == 1 ? 'item' : 'items'} to use today';
    }
    final soon = _items
        .where((item) => item.daysUntilExpiry >= 1 && item.daysUntilExpiry <= 3)
        .toList();
    if (soon.isNotEmpty) {
      return '${soon.length} ${soon.length == 1 ? 'item' : 'items'} expiring soon';
    }
    return 'All clear for today';
  }

  String get heroSubtitle {
    final dueNow = useToday;
    if (dueNow.isNotEmpty) {
      return 'Use ${dueNow.first.name} first.';
    }
    final soon = _items
        .where((item) => item.daysUntilExpiry >= 1 && item.daysUntilExpiry <= 3)
        .toList();
    if (soon.isNotEmpty) {
      final first = soon.first;
      return '${first.name} goes first — within ${first.daysUntilExpiry} day${first.daysUntilExpiry == 1 ? '' : 's'}.';
    }
    return 'Nothing is about to spoil. Nice one.';
  }

  /// Reacts to login/logout changes coming from the parent widget.
  void setAuthenticated(bool value) {
    if (_isAuthenticated == value) return;
    _isAuthenticated = value;
    unawaited(_load(initial: true));
  }

  /// Pull-to-refresh / retry entry point.
  Future<void> refresh() => _load(initial: false);

  Future<void> _load({required bool initial}) async {
    final generation = ++_requestGeneration;
    _isLoading = true;
    _errorMessage = null;
    _notify();

    if (!_isAuthenticated) {
      _items = const [];
      _isLoading = false;
      _errorMessage = StateError(
        'Sign in to view your pantry items.',
      ).toString();
      _notify();
      return;
    }

    try {
      final fetched = await _repository.fetchItems();
      if (_disposed || generation != _requestGeneration) return;
      _items = fetched;
      _errorMessage = null;
    } catch (e) {
      if (_disposed || generation != _requestGeneration) return;
      // Keep previously loaded items only when a background refresh fails.
      if (initial || _items.isEmpty) {
        _items = const [];
      }
      _errorMessage = e.toString();
    } finally {
      if (!_disposed && generation == _requestGeneration) {
        _isLoading = false;
        _notify();
      }
    }
  }

  /// Creates or updates an item through the repository, then refreshes state
  /// in the background. Returning as soon as the write finishes lets the form
  /// close immediately instead of sitting on "Saving..." through a slow full
  /// network refresh. [_load] uses a request generation counter so overlapping
  /// refreshes never overwrite newer results.
  /// Returns the persisted item ID (useful for notification scheduling).
  Future<String> saveItem(
    ManualPantryItemDraft draft, {
    PantryItem? existing,
  }) async {
    final String id;
    if (existing == null) {
      id = await _repository.addItem(draft);
    } else {
      await _repository.updateItem(existing.id, draft);
      id = existing.id;
    }
    unawaited(_load(initial: false));
    return id;
  }

  /// Deletes an item through the repository and refreshes state in the
  /// background so the UI updates promptly after the write.
  Future<void> deleteItem(PantryItem item) async {
    await _repository.deleteItem(item.id);
    unawaited(_load(initial: false));
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
