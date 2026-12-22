import 'package:flutter_edge_ai/flutter_edge_ai.dart';

import 'llm_backend.dart';

class LocalLlmBackend implements LlmBackend {
  /// Pass `modelCubit.ensureModel` so the model is reloaded if it was
  /// released before the camera opened.
  LocalLlmBackend(this._getModel);
  final Future<InferenceModel> Function() _getModel;

  static const _maxChunks = 150; // a real answer is about 30-50

  @override
  String get id => 'local';
  @override
  bool get isOnDevice => true;
  @override
  bool get supportsMultiItem => false;

  @override
  Future<String> completeJson({
    required String systemPrompt,
    required String userMessage,
    required Map<String, dynamic> jsonSchema,
  }) async {
    final model = await _getModel();
    final format = ResponseFormat.jsonSchema(jsonSchema);
    final refusal = model.refusalFor(format);
    if (refusal != null) throw refusal;

    final chat = await model.openChat(
      responseFormat: format,
      systemInstruction: systemPrompt,
    );
    try {
      await chat.addQueryChunk(Message.text(text: userMessage, isUser: true));
      final buf = StringBuffer();
      var chunks = 0;
      await for (final r in chat.generateChatResponseAsync()) {
        if (r is TextResponse) {
          buf.write(r.token);
          if (++chunks > _maxChunks) {
            throw const FormatException('runaway generation');
          }
        }
      }
      return buf.toString();
    } on NonConformingStructuredOutputException catch (e) {
      throw FormatException('output did not match the schema: $e');
    } on IncompleteStructuredOutputException catch (e) {
      throw FormatException('output was cut off: $e');
    } finally {
      await chat.close();
    }
  }
}