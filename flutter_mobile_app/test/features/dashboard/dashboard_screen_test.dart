import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_expiry_guide/features/dashboard/models/manual_pantry_item_draft.dart';
import 'package:smart_expiry_guide/features/dashboard/models/pantry_item.dart';
import 'package:smart_expiry_guide/features/dashboard/screens/dashboard_screen.dart';
import 'package:smart_expiry_guide/features/dashboard/services/pantry_repository.dart';

void main() {
  testWidgets('dashboard lays out on a compact device width', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: DashboardScreen(
          isAuthenticated: true,
          supabaseRepository: _FakePantryRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Today in Sibu'), findsOneWidget);
    expect(find.text('Add food'), findsOneWidget);
  });

  testWidgets('hero add action opens photo and manual-entry options', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: DashboardScreen(
          isAuthenticated: true,
          supabaseRepository: _FakePantryRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add food'));
    await tester.pumpAndSettle();

    expect(find.text('Take Photo'), findsOneWidget);
    expect(find.text('Gallery'), findsOneWidget);
    expect(find.text('Manual Entry'), findsOneWidget);
  });

  testWidgets('selects Supabase data only when authenticated', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: DashboardScreen(
          isAuthenticated: false,
          supabaseRepository: _FakePantryRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Icon &&
            widget.icon == Icons.cloud_off_outlined &&
            widget.size == 20,
      ),
      findsOneWidget,
    );
    expect(find.text('Could not load pantry items'), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(
        home: DashboardScreen(
          isAuthenticated: true,
          supabaseRepository: _FakePantryRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.cloud_done_rounded), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Connected item'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Connected item'), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(
        home: DashboardScreen(
          isAuthenticated: false,
          supabaseRepository: _FakePantryRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Icon &&
            widget.icon == Icons.cloud_off_outlined &&
            widget.size == 20,
      ),
      findsOneWidget,
    );
  });

  testWidgets('editing a pantry item pre-fills and updates the same record', (
    tester,
  ) async {
    final repository = _RecordingPantryRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: DashboardScreen(
          isAuthenticated: true,
          supabaseRepository: repository,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Connected item'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    await tester.tap(find.text('Connected item'));
    await tester.pumpAndSettle();

    expect(find.text('Edit Food Item'), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(find.byType(TextFormField).at(0))
          .controller!
          .text,
      'Connected item',
    );
    expect(
      tester
          .widget<TextFormField>(find.byType(TextFormField).at(1))
          .controller!
          .text,
      '2',
    );
    expect(
      tester
          .widget<DropdownButton<String>>(
            find.byType(DropdownButton<String>).first,
          )
          .value,
      'Test',
    );
    expect(find.text('01/01/2099'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Updated item');
    await tester.ensureVisible(find.text('Save Changes'));
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    expect(repository.updatedId, 'test-1');
    expect(repository.updatedDraft?.name, 'Updated item');
    expect(repository.addCount, 0);
  });

  testWidgets('deleting a pantry item requires confirmation and refreshes', (
    tester,
  ) async {
    final repository = _RecordingPantryRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: DashboardScreen(
          isAuthenticated: true,
          supabaseRepository: repository,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Connected item'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    await tester.tap(find.byTooltip('Item actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete item'));
    await tester.pumpAndSettle();
    expect(repository.deletedId, isNull);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repository.deletedId, isNull);

    await tester.tap(find.byTooltip('Item actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete item'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(repository.deletedId, 'test-1');
    expect(repository.fetchCount, 2);
    expect(find.text('Connected item'), findsNothing);
  });
}

class _FakePantryRepository implements PantryRepository {
  const _FakePantryRepository();

  @override
  Future<List<PantryItem>> fetchItems() async => [
    PantryItem(
      id: 'test-1',
      name: 'Connected item',
      category: 'Test',
      expiryDate: DateTime(2099, 1, 1),
      quantity: 1,
    ),
  ];

  @override
  Future<String> addItem(ManualPantryItemDraft draft) async => "fake-item-id";

  @override
  Future<void> updateItem(String id, ManualPantryItemDraft draft) async {}

  @override
  Future<void> deleteItem(String id) async {}
}

class _RecordingPantryRepository implements PantryRepository {
  final List<PantryItem> items = [
    PantryItem(
      id: 'test-1',
      name: 'Connected item',
      category: 'Test',
      expiryDate: DateTime(2099, 1, 1),
      quantity: 2,
    ),
  ];

  int fetchCount = 0;
  int addCount = 0;
  String? updatedId;
  ManualPantryItemDraft? updatedDraft;
  String? deletedId;

  @override
  Future<List<PantryItem>> fetchItems() async {
    fetchCount++;
    return List.of(items);
  }

  @override
  Future<String> addItem(ManualPantryItemDraft draft) async {
    addCount++;
    return 'fake-item-id';
  }

  @override
  Future<void> updateItem(String id, ManualPantryItemDraft draft) async {
    updatedId = id;
    updatedDraft = draft;
    items.removeWhere((item) => item.id == id);
    items.add(
      PantryItem(
        id: id,
        name: draft.name,
        category: draft.category,
        expiryDate: draft.expiryDate,
        quantity: draft.quantity,
      ),
    );
  }

  @override
  Future<void> deleteItem(String id) async {
    deletedId = id;
    items.removeWhere((item) => item.id == id);
  }
}
