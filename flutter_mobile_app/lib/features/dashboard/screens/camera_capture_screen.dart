import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/widgets/surface_card.dart';
import '../services/image_text_recognition_service.dart';

/// Dashboard-owned camera/gallery flow. OCR runs on-device; the selected
/// photo is handed to the manual-entry sheet, which uploads it to Supabase
/// Storage when the item is saved.
/// Add `NSCameraUsageDescription` and `NSPhotoLibraryUsageDescription` to the
/// generated iOS Runner/Info.plist before building for iOS. ML Kit requires
/// iOS 15+ and platform-specific setup; it only supports Android and iOS.
class CameraCaptureScreen extends StatefulWidget {
  const CameraCaptureScreen({
    super.key,
    required this.fromGallery,
    required this.onClose,
    required this.onManualEntry,
    this.isActive = false,
    this.imagePicker,
    this.textRecognitionService,
  });

  final bool fromGallery;
  final VoidCallback onClose;

  /// Called with the currently selected photo (null if none) so the manual
  /// entry form can save it together with the item.
  final ValueChanged<XFile?> onManualEntry;
  final bool isActive;
  final ImagePicker? imagePicker;
  final ImageTextRecognitionService? textRecognitionService;

  @override
  State<CameraCaptureScreen> createState() => _CameraCaptureScreenState();
}

class _CameraCaptureScreenState extends State<CameraCaptureScreen> {
  late final ImagePicker _picker;
  late final ImageTextRecognitionService _textRecognitionService;
  XFile? _selectedImage;
  String? _pickerError;
  String? _recognizedText;
  String? _recognitionError;
  bool _isPicking = false;
  bool _isRecognizing = false;
  bool _hasContinued = false;
  late bool _useGallery;

  void _continueToManualEntry() {
    if (_hasContinued || _isPicking || _isRecognizing) return;
    _hasContinued = true;
    widget.onManualEntry(_selectedImage);
  }

  @override
  void initState() {
    super.initState();
    _picker = widget.imagePicker ?? ImagePicker();
    _textRecognitionService =
        widget.textRecognitionService ?? MlKitImageTextRecognitionService();
    _useGallery = widget.fromGallery;
  }

  @override
  void didUpdateWidget(covariant CameraCaptureScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.fromGallery != oldWidget.fromGallery) {
      _useGallery = widget.fromGallery;
    }

    if (widget.isActive &&
        (!oldWidget.isActive || widget.fromGallery != oldWidget.fromGallery)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.isActive) _pickImage();
      });
    }
  }

  Future<void> _pickImage({bool? fromGallery}) async {
    if (_isPicking || _isRecognizing) return;

    final useGallery = fromGallery ?? _useGallery;
    setState(() {
      _isPicking = true;
      _useGallery = useGallery;
      _selectedImage = null;
      _pickerError = null;
      _recognizedText = null;
      _recognitionError = null;
    });

    try {
      final image = await _picker.pickImage(
        source: useGallery ? ImageSource.gallery : ImageSource.camera,
        imageQuality: 85,
        maxWidth: 1800,
      );
      if (!mounted) return;
      if (image != null) setState(() => _selectedImage = image);
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        _pickerError =
            error.message ?? 'Could not open the selected image source.';
      });
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  Future<void> _recognizeText() async {
    final image = _selectedImage;
    if (image == null || _isRecognizing) return;

    setState(() {
      _isRecognizing = true;
      _recognizedText = null;
      _recognitionError = null;
    });

    try {
      final text = await _textRecognitionService.recognizeText(image.path);
      if (!mounted) return;
      setState(() => _recognizedText = text);
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        _recognitionError =
            error.message ?? 'Could not read text from this image.';
      });
    } on MissingPluginException {
      if (!mounted) return;
      setState(() {
        _recognitionError =
            'Text recognition is available on Android and iOS only.';
      });
    } finally {
      if (mounted) setState(() => _isRecognizing = false);
    }
  }

  @override
  void dispose() {
    if (widget.textRecognitionService == null) {
      unawaited(_textRecognitionService.close());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = _useGallery ? 'Choose a Photo' : 'Take Photo';
    final previewWidth = MediaQuery.sizeOf(context).width;

    return Scaffold(
      backgroundColor: const Color(0xFFF3F6F4),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 20, 12),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Back',
                    onPressed: widget.onClose,
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const Expanded(
                    child: Text(
                      'Add New Food',
                      style: TextStyle(
                        color: Color(0xFF20352A),
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: widget.onClose,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                children: [
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF20352A),
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Place one food item inside the frame',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF5D6F66),
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 18),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final maxPreviewHeight =
                          MediaQuery.sizeOf(context).height * 0.48;
                      final desiredPreviewHeight = constraints.maxWidth /
                          (previewWidth < 360 ? 0.98 : 1.08);
                      return SizedBox(
                        height: desiredPreviewHeight < maxPreviewHeight
                            ? desiredPreviewHeight
                            : maxPreviewHeight,
                        child: SurfaceCard(
                          padding: EdgeInsets.zero,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(15),
                            child: _selectedImage == null
                                ? ColoredBox(
                                    color: const Color(0xFFE2E9D7),
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        Icon(
                                          _useGallery
                                              ? Icons.photo_library_outlined
                                              : Icons.camera_alt_outlined,
                                          size: 88,
                                          color: const Color(0xFF1F7A52)
                                              .withAlpha(150),
                                        ),
                                        const Positioned.fill(
                                          child: CustomPaint(
                                            painter: _ScannerFramePainter(),
                                          ),
                                        ),
                                        Positioned(
                                          bottom: 18,
                                          child: _PreviewPill(
                                            text: _isPicking
                                                ? 'Opening...'
                                                : _useGallery
                                                    ? 'Gallery'
                                                    : 'Camera',
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : Image.file(
                                    File(_selectedImage!.path),
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) {
                                      return const Center(
                                        child: Text(
                                          'Could not display this photo.',
                                          style: TextStyle(
                                            color: Color(0xFF5D6F66),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _selectedImage == null
                        ? 'Choose a photo of a food label or receipt to read its printed text.'
                        : 'Photo selected. It is saved with the item when you continue.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF5D6F66),
                      fontSize: 12,
                    ),
                  ),
                  if (_pickerError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _pickerError!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFFB3352F),
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  if (_selectedImage != null) ...[
                    FilledButton.icon(
                      onPressed: _isRecognizing ? null : _recognizeText,
                      icon: _isRecognizing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.document_scanner_outlined),
                      label: Text(
                        _isRecognizing
                            ? 'Reading text...'
                            : 'Read text from image',
                      ),
                    ),
                    if (_recognitionError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _recognitionError!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFFB3352F),
                          fontSize: 12,
                        ),
                      ),
                    ],
                    if (_recognizedText != null) ...[
                      const SizedBox(height: 12),
                      _RecognizedTextCard(text: _recognizedText!),
                    ],
                    const SizedBox(height: 8),
                  ],
                  FilledButton.icon(
                    onPressed: _isPicking || _isRecognizing
                        ? null
                        : () => _pickImage(),
                    icon: Icon(
                      _useGallery
                          ? Icons.photo_library_outlined
                          : Icons.camera_alt_outlined,
                    ),
                    label: Text(
                      _isPicking
                          ? 'Opening...'
                          : _selectedImage == null
                              ? _useGallery
                                  ? 'Choose from Gallery'
                                  : 'Take Photo'
                              : _useGallery
                                  ? 'Choose Another Photo'
                                  : 'Retake Photo',
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _isPicking || _isRecognizing
                        ? null
                        : () => _pickImage(fromGallery: !_useGallery),
                    icon: Icon(
                      _useGallery
                          ? Icons.camera_alt_outlined
                          : Icons.photo_library_outlined,
                    ),
                    label: Text(
                      _useGallery ? 'Switch to Camera' : 'Choose from Gallery',
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.tonalIcon(
                    onPressed: _isPicking || _isRecognizing
                        ? null
                        : _continueToManualEntry,
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Enter details manually'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecognizedTextCard extends StatelessWidget {
  const _RecognizedTextCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Text found — please check it',
            style: TextStyle(
              color: Color(0xFF20352A),
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          if (text.isEmpty)
            const Text(
              'No readable text found. Try a clearer, well-lit photo.',
              style: TextStyle(color: Color(0xFF5D6F66), fontSize: 13),
            )
          else
            SelectableText(
              text,
              style: const TextStyle(
                color: Color(0xFF20352A),
                fontSize: 13,
                height: 1.4,
              ),
            ),
        ],
      ),
    );
  }
}

class _PreviewPill extends StatelessWidget {
  const _PreviewPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(225),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xFF20352A),
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ScannerFramePainter extends CustomPainter {
  const _ScannerFramePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF1F7A52)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const cornerLength = 34.0;
    const inset = 24.0;
    final right = size.width - inset;
    final bottom = size.height - inset;

    final corners = <Path>[
      Path()
        ..moveTo(inset, inset + cornerLength)
        ..lineTo(inset, inset)
        ..lineTo(inset + cornerLength, inset),
      Path()
        ..moveTo(right - cornerLength, inset)
        ..lineTo(right, inset)
        ..lineTo(right, inset + cornerLength),
      Path()
        ..moveTo(inset, bottom - cornerLength)
        ..lineTo(inset, bottom)
        ..lineTo(inset + cornerLength, bottom),
      Path()
        ..moveTo(right - cornerLength, bottom)
        ..lineTo(right, bottom)
        ..lineTo(right, bottom - cornerLength),
    ];

    for (final corner in corners) {
      canvas.drawPath(corner, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ScannerFramePainter oldDelegate) => false;
}
