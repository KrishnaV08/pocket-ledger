import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

sealed class LostScanResult {
  const LostScanResult();
}

class LostScanText extends LostScanResult {
  const LostScanText(this.text);
  final String text;
}

class LostScanError extends LostScanResult {
  const LostScanError(this.message);
  final String message;
}

class ReceiptScanner {
  ReceiptScanner({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;
  TextRecognizer? _recognizer;
  bool _disposed = false;

  TextRecognizer get _activeRecognizer =>
      _recognizer ??= TextRecognizer(script: TextRecognitionScript.latin);

  /// Picks or captures an image and returns cleaned OCR text, or null if cancelled.
  Future<String?> scan(ImageSource source) async {
    final file = await _picker.pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
      requestFullMetadata: false,
    );
    if (file == null || _disposed) return null;

    return _recognizeFile(file.path);
  }

  /// Recovers a camera capture if Android destroyed the Activity/process while
  /// the camera app was open. Returns null when there is no lost capture.
  Future<LostScanResult?> retrieveLostScan() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;

    final response = await _picker.retrieveLostData();
    if (response.isEmpty || _disposed) return null;

    final file = response.file;
    if (file == null) {
      return response.exception != null
          ? const LostScanError('Failed to scan receipt. Try a clearer photo.')
          : null;
    }

    try {
      final text = await _recognizeFile(file.path);
      if (text == null || text.trim().isEmpty) {
        return const LostScanError('Could not read any text from that receipt.');
      }
      return LostScanText(text);
    } catch (_) {
      return const LostScanError('Failed to scan receipt. Try a clearer photo.');
    }
  }

  Future<String?> _recognizeFile(String path) async {
    if (_disposed) return null;
    final inputImage = InputImage.fromFilePath(path);
    final result = await _activeRecognizer.processImage(inputImage);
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

  Future<void> dispose() {
    _disposed = true;
    final recognizer = _recognizer;
    _recognizer = null;
    return recognizer?.close() ?? Future.value();
  }
}
