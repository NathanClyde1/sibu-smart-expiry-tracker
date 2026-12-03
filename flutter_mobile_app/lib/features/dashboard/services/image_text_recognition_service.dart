import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

abstract interface class ImageTextRecognitionService {
  Future<String> recognizeText(String imagePath);

  Future<void> close();
}

class MlKitImageTextRecognitionService implements ImageTextRecognitionService {
  MlKitImageTextRecognitionService()
      : _recognizer = TextRecognizer(script: TextRecognitionScript.latin);

  final TextRecognizer _recognizer;

  @override
  Future<String> recognizeText(String imagePath) async {
    final image = InputImage.fromFilePath(imagePath);
    final result = await _recognizer.processImage(image);
    return result.text.trim();
  }

  @override
  Future<void> close() => _recognizer.close();
}
