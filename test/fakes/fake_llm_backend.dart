import 'package:pocket_ledger/llm/llm_backend.dart';

/// Returns canned answers in order. A String is returned; anything else is thrown.
class FakeLlmBackend implements LlmBackend {
  FakeLlmBackend(Iterable<Object> responses,
      {this.multi = false, this.onDevice = true})
      : _responses = List.of(responses);

  final List<Object> _responses;
  final bool multi;
  final bool onDevice;

  /// Every userMessage the extractor sent, in order.
  final calls = <String>[];

  @override
  String get id => 'fake';
  @override
  bool get isOnDevice => onDevice;
  @override
  bool get supportsMultiItem => multi;

  @override
  Future<String> completeJson({
    required String systemPrompt,
    required String userMessage,
    required Map<String, dynamic> jsonSchema,
  }) async {
    calls.add(userMessage);
    if (_responses.isEmpty) throw StateError('FakeLlmBackend: no response left');
    final next = _responses.removeAt(0);
    if (next is String) return next;
    throw next;
  }
}