import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

class ReceiptScanner {
  ReceiptScanner({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;
  final TextRecognizer _recognizer = TextRecognizer(
    script: TextRecognitionScript.latin,
  );

  /// Picks or captures an image and returns cleaned OCR text, or null if cancelled.
  Future<String?> scan(ImageSource source) async {
    final file = await _picker.pickImage(
      source: source,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (file == null) return null;

    final inputImage = InputImage.fromFilePath(file.path);
    final result = await _recognizer.processImage(inputImage);
    return _clean(result.text);
  }

  /// Strips blank lines, collapses spaces, and caps length for the on-device LLM.
  String _clean(String raw) {
    final lines = raw
        .split('\n')
        .map((l) => l.replaceAll(RegExp(r'\s+'), ' ').trim())
        .where((l) => l.length > 1)
        .toList();

    final joined = lines.join('\n');
    const maxChars = 900;
    if (joined.length <= maxChars) return joined;

    // Keep the top (merchant/date) and bottom (grand total), drop middle line items
    final head = joined.substring(0, 350);
    final tail = joined.substring(joined.length - 500);
    return '$head\n...\n$tail';
  }

  Future<void> dispose() => _recognizer.close();
}
