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
  Future<void> addItem(ManualPantryItemDraft draft) async {}

  @override
  Future<void> deleteItem(String id) async {}
}
