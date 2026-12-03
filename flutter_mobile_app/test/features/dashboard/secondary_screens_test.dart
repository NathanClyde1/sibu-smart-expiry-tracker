import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:smart_expiry_guide/features/map_disposal/dashboard/screens/camera_capture_screen.dart';
import 'package:smart_expiry_guide/features/map_disposal/dashboard/screens/inventory_screen.dart';
import 'package:smart_expiry_guide/features/map_disposal/dashboard/services/image_text_recognition_service.dart';
import 'package:smart_expiry_guide/features/map_disposal/dashboard/widgets/add_item_options_sheet.dart';
import 'package:smart_expiry_guide/features/map_disposal/dashboard/widgets/manual_entry_sheet.dart';

void main() {
  testWidgets('add options offer camera, gallery and manual entry', (
    tester,
  ) async {
    String? selectedOption;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => FilledButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                builder: (_) => AddItemOptionsSheet(
                  onTakePhoto: () => selectedOption = 'camera',
                  onChooseGallery: () => selectedOption = 'gallery',
                  onManualEntry: () => selectedOption = 'manual',
                ),
              ),
              child: const Text('Open add options'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open add options'));
    await tester.pumpAndSettle();
    expect(find.text('Take Photo'), findsOneWidget);
    expect(find.text('Gallery'), findsOneWidget);
    expect(find.text('Manual Entry'), findsOneWidget);
    await tester.tap(find.text('Manual Entry'));
    expect(selectedOption, 'manual');
  });

  testWidgets('inventory lists the sample storage locations', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: InventoryScreen()));

    expect(find.text('Pantry'), findsOneWidget);
    expect(find.text('Kitchen'), findsOneWidget);
    expect(find.text('Fridge'), findsOneWidget);
    expect(find.text('Freezer'), findsOneWidget);
    expect(find.text('Sample location counts · not synced'), findsOneWidget);
  });

  testWidgets('manual entry validates fields and does not claim to save', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: ManualEntrySheet()),
      ),
    );

    final dropdownFields = find.byType(DropdownButton<String>);
    final numberFields = find.byType(TextFormField);
    expect(
      tester.getRect(find.text('Category')).bottom,
      lessThan(tester.getRect(dropdownFields.at(0)).top),
    );
    expect(
      tester.getRect(find.text('Quantity')).bottom,
      lessThan(tester.getRect(numberFields.at(1)).top),
    );
    expect(
      tester.getRect(find.text('Storage Location')).bottom,
      lessThan(tester.getRect(dropdownFields.at(1)).top),
    );

    await tester.ensureVisible(find.text('Save Food Item'));
    await tester.tap(find.text('Save Food Item'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a food name'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'Yogurt');
    await tester.ensureVisible(find.text('Save Food Item'));
    await tester.tap(find.text('Save Food Item'));
    await tester.pumpAndSettle();
    expect(
      find.text('Saving is not connected yet. This item has not been saved.'),
      findsOneWidget,
    );
  });

  testWidgets('camera screen exposes capture controls on a compact device', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: CameraCaptureScreen(
          fromGallery: false,
          onClose: _noOp,
          onManualEntry: _noOp,
          imagePicker: _FakeImagePicker(XFile('test-image.jpg')),
          textRecognitionService: const _FakeTextRecognitionService(),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.widgetWithText(FilledButton, 'Take Photo'), findsOneWidget);
    expect(find.text('Choose from Gallery'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Take Photo'));
    await tester.pump();
    expect(find.text('Read text from image'), findsOneWidget);
    await tester.tap(find.text('Read text from image'));
    await tester.pump();
    expect(find.text('EXP 12/12/2026\nMILK'), findsOneWidget);
  });
}

void _noOp() {}

class _FakeImagePicker extends ImagePicker {
  _FakeImagePicker(this.image);

  final XFile image;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async =>
      image;
}

class _FakeTextRecognitionService implements ImageTextRecognitionService {
  const _FakeTextRecognitionService();

  @override
  Future<String> recognizeText(String imagePath) async =>
      'EXP 12/12/2026\nMILK';

  @override
  Future<void> close() async {}
}
