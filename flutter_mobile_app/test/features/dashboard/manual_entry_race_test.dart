import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_expiry_guide/features/dashboard/models/manual_pantry_item_draft.dart';
import 'package:smart_expiry_guide/features/dashboard/widgets/manual_entry_sheet.dart';

Widget _host(Future<void> Function(ManualPantryItemDraft) onSave) {
  return MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: Column(
          children: [
            const Text('Host home'),
            ElevatedButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => ManualEntrySheet(onSave: onSave),
              ),
              child: const Text('Open sheet'),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _openAndFillName(WidgetTester tester) async {
  await tester.tap(find.text('Open sheet'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextFormField).first, 'Apple');
  await tester.ensureVisible(find.text('Save Food Item'));
  await tester.pumpAndSettle();
}

void _useTallViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('rapid double tap on save submits once and keeps host route', (
    tester,
  ) async {
    _useTallViewport(tester);
    var saveCalls = 0;
    await tester.pumpWidget(
      _host((draft) async {
        saveCalls++;
        await Future<void>.delayed(const Duration(milliseconds: 80));
      }),
    );

    await _openAndFillName(tester);
    await tester.tap(find.text('Save Food Item'));
    await tester.pump(); // first save starts, button becomes disabled
    expect(find.text('Saving...'), findsOneWidget);

    await tester.tap(find.text('Saving...'), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(saveCalls, 1);
    expect(find.text('Host home'), findsOneWidget);
    expect(find.text('Save Food Item'), findsNothing);
  });

  testWidgets('dismissing sheet during slow save never pops host route', (
    tester,
  ) async {
    _useTallViewport(tester);
    final completer = Completer<void>();
    await tester.pumpWidget(_host((draft) => completer.future));

    await _openAndFillName(tester);
    await tester.tap(find.text('Save Food Item'));
    await tester.pump();

    // User dismisses the bottom sheet via the barrier while save is pending.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('Host home'), findsOneWidget);

    completer.complete();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Host home'), findsOneWidget);
  });

  testWidgets(
    'failed save keeps sheet open with message and re-enables button',
    (tester) async {
      _useTallViewport(tester);
      await tester.pumpWidget(
        _host((draft) async {
          throw Exception('network timeout');
        }),
      );

      await _openAndFillName(tester);
      await tester.tap(find.text('Save Food Item'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Host home'), findsOneWidget);
      expect(find.text('Save Food Item'), findsOneWidget);
      expect(find.textContaining('Could not save item'), findsOneWidget);
    },
  );
}
