/// Why a backend call failed. Lets the UI show an actionable message
/// instead of a generic "couldn't understand that".
enum LlmFailureKind {
  invalidKey, // 401/403
  rateLimited, // 429 or quota exhausted
  offline, // no connection
  timeout,
  badResponse, // the model answered, but not with usable JSON
  unsupported, // this backend must not handle this request
}

class LlmException implements Exception {
  const LlmException(this.kind, this.message);
  final LlmFailureKind kind;
  final String message;

  /// Only a malformed answer is worth asking again. Retrying a bad key
  /// or a rate limit just wastes time (and money).
  bool get retryable => kind == LlmFailureKind.badResponse;

  @override
  String toString() => 'LlmException(${kind.name}): $message';
}

abstract class LlmBackend {
  /// 'local', 'gemini', 'openai', ...
  String get id;

  /// True only if the text never leaves the phone.
  bool get isOnDevice;

  /// True if one call can handle a whole multi-expense sentence.
  /// The 1B on-device model can't, so it gets one clause per call.
  bool get supportsMultiItem;

  /// Returns the model's raw JSON text. Validation happens in the caller.
  Future<String> completeJson({
    required String systemPrompt,
    required String userMessage,
    required Map<String, dynamic> jsonSchema,
  });
}