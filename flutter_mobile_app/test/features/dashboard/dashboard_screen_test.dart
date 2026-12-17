import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
      const MaterialApp(home: DashboardScreen(isAuthenticated: false)),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Your pantry'), findsOneWidget);
  });

  testWidgets('dashboard add action opens photo and manual-entry options', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: DashboardScreen(isAuthenticated: false)),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Add item'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Add item'));
    await tester.pumpAndSettle();

    expect(find.text('Take Photo'), findsOneWidget);
    expect(find.text('Gallery'), findsOneWidget);
    expect(find.text('Manual Entry'), findsOneWidget);
  });

  testWidgets('selects preview or Supabase data based on authentication', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: DashboardScreen(
          isAuthenticated: false,
          supabaseRepository: _FakePantryRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Preview version'), findsOneWidget);
    expect(find.byType(Switch), findsNothing);

    final verticalScroll = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Avocado'),
      200,
      scrollable: verticalScroll,
    );
    expect(find.text('Avocado'), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(
        home: DashboardScreen(
          isAuthenticated: true,
          supabaseRepository: _FakePantryRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Account pantry'), findsOneWidget);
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
    expect(find.text('Preview version'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Avocado'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Avocado'), findsOneWidget);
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
}
