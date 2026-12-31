import 'package:flutter_test/flutter_test.dart';
import 'package:smart_expiry_guide/features/dashboard/models/manual_pantry_item_draft.dart';
import 'package:smart_expiry_guide/features/dashboard/models/pantry_item.dart';
import 'package:smart_expiry_guide/features/dashboard/services/pantry_repository.dart';
import 'package:smart_expiry_guide/features/dashboard/viewmodels/pantry_view_model.dart';

PantryItem _item(String id, String name, int daysFromNow) {
  final now = DateTime.now();
  return PantryItem(
    id: id,
    name: name,
    category: 'Produce',
    expiryDate: DateTime(now.year, now.month, now.day + daysFromNow),
    quantity: 1,
  );
}

void main() {
  group('PantryViewModel', () {
    test(
      'loads items and exposes derived urgency groups and hero copy',
      () async {
        final repo = _FakeRepo(
          items: [
            _item('1', 'Milk', 0),
            _item('2', 'Bread', 2),
            _item('3', 'Rice', 30),
          ],
        );
        final vm = PantryViewModel(repository: repo, isAuthenticated: true);
        await _settle(vm);

        expect(vm.errorMessage, isNull);
        expect(vm.isInitialLoading, isFalse);
        expect(vm.items.length, 3);
        expect(vm.useToday.map((e) => e.name), ['Milk']);
        expect(vm.thisWeek.map((e) => e.name), ['Bread']);
        expect(vm.fresh.map((e) => e.name), ['Rice']);
        expect(vm.expiringSoonCount, 2);
        expect(vm.heroHeadline, '1 item to use today');
        expect(vm.heroSubtitle, 'Use Milk first.');
        vm.dispose();
      },
    );

    test(
      'shows hero expiring-soon and all-clear states from derived data',
      () async {
        final soonRepo = _FakeRepo(items: [_item('1', 'Spinach', 1)]);
        final soonVm = PantryViewModel(
          repository: soonRepo,
          isAuthenticated: true,
        );
        await _settle(soonVm);
        expect(soonVm.heroHeadline, '1 item expiring soon');
        expect(soonVm.heroSubtitle, 'Spinach goes first — within 1 day.');
        soonVm.dispose();

        final clearRepo = _FakeRepo(items: [_item('1', 'Rice', 20)]);
        final clearVm = PantryViewModel(
          repository: clearRepo,
          isAuthenticated: true,
        );
        await _settle(clearVm);
        expect(clearVm.heroHeadline, 'All clear for today');
        clearVm.dispose();
      },
    );

    test(
      'unauthenticated view does not query repository and surfaces error',
      () async {
        final repo = _FakeRepo(items: [_item('1', 'Milk', 0)]);
        final vm = PantryViewModel(repository: repo, isAuthenticated: false);
        await _settle(vm);

        expect(repo.fetchCount, 0);
        expect(vm.errorMessage, isNotNull);
        expect(vm.items, isEmpty);

        vm.setAuthenticated(true);
        await _settle(vm);
        expect(repo.fetchCount, 1);
        expect(vm.errorMessage, isNull);
        expect(vm.items.length, 1);
        vm.dispose();
      },
    );

    test(
      'notifies listeners on state changes and recovers after errors',
      () async {
        final repo = _FakeRepo(
          shouldFail: true,
          items: [_item('1', 'Eggs', 2)],
        );
        final vm = PantryViewModel(repository: repo, isAuthenticated: true);
        var notifications = 0;
        vm.addListener(() => notifications++);

        await _settle(vm);
        expect(vm.errorMessage, isNotNull);
        expect(notifications, greaterThan(0));

        repo.shouldFail = false;
        await vm.refresh();
        expect(vm.errorMessage, isNull);
        expect(vm.items.single.name, 'Eggs');
        vm.dispose();
      },
    );

    test(
      'saveItem and deleteItem delegate to repository and refresh state',
      () async {
        final repo = _FakeRepo(items: []);
        final vm = PantryViewModel(repository: repo, isAuthenticated: true);
        await _settle(vm);

        final draft = ManualPantryItemDraft(
          name: 'Tomato',
          category: 'Produce',
          expiryDate: DateTime.now().add(const Duration(days: 2)),
          quantity: 3,
          purchaseDate: DateTime.now(),
          storageLocation: 'Fridge',
        );
        final id = await vm.saveItem(draft);
        expect(id, isNotEmpty);
        await _settle(vm);
        expect(vm.items.single.name, 'Tomato');

        await vm.deleteItem(vm.items.single);
        await _settle(vm);
        expect(vm.items, isEmpty);
        expect(repo.deletedIds, hasLength(1));
        vm.dispose();
      },
    );
  });
}

Future<void> _settle(PantryViewModel vm) async {
  for (var i = 0; i < 10 && vm.isLoading; i++) {
    await Future<void>.delayed(Duration.zero);
  }
  await Future<void>.delayed(Duration.zero);
}

class _FakeRepo implements PantryRepository {
  _FakeRepo({List<PantryItem>? items, this.shouldFail = false})
    : items = List.of(items ?? []);

  final List<PantryItem> items;
  bool shouldFail;
  int fetchCount = 0;
  final List<String> deletedIds = [];

  @override
  Future<List<PantryItem>> fetchItems() async {
    fetchCount++;
    if (shouldFail) throw Exception('network down');
    return List.of(items);
  }

  @override
  Future<String> addItem(ManualPantryItemDraft draft) async {
    final id = 'new-${items.length + 1}';
    items.add(
      PantryItem(
        id: id,
        name: draft.name,
        category: draft.category,
        expiryDate: draft.expiryDate,
        quantity: draft.quantity,
      ),
    );
    return id;
  }

  @override
  Future<void> updateItem(String id, ManualPantryItemDraft draft) async {
    final index = items.indexWhere((e) => e.id == id);
    if (index >= 0) {
      items[index] = PantryItem(
        id: id,
        name: draft.name,
        category: draft.category,
        expiryDate: draft.expiryDate,
        quantity: draft.quantity,
      );
    }
  }

  @override
  Future<void> deleteItem(String id) async {
    deletedIds.add(id);
    items.removeWhere((e) => e.id == id);
  }
}
