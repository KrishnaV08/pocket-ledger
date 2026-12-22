import 'dart:convert';

import 'package:http/http.dart' as http;

import 'cloud_llm_backend.dart';
import 'cloud_providers.dart';
import 'llm_backend.dart';

const _pingSchema = <String, dynamic>{
  'type': 'object',
  'properties': {
    'ok': {'type': 'boolean'},
  },
  'required': ['ok'],
  'additionalProperties': false,
};

/// Sends one tiny structured request with the user's own key and model.
/// It checks the key, the model ID, structured-output support and remaining
/// credit in one go. Costs a fraction of a paisa. Throws [LlmException].
Future<void> validateCloudConfig(CloudConfig config, {http.Client? client}) async {
  final backend = CloudLlmBackend(config, client: client);
  try {
    final raw = await backend.completeJson(
      systemPrompt: 'Reply with the JSON object {"ok": true}.',
      userMessage: 'ping',
      jsonSchema: _pingSchema,
    );
    final j = jsonDecode(raw);
    if (j is! Map) {
      throw const LlmException(LlmFailureKind.badResponse,
          'This model did not return the structured JSON the app needs.');
    }
  } on FormatException {
    throw const LlmException(LlmFailureKind.badResponse,
        'This model did not return the structured JSON the app needs.');
  } finally {
    backend.close();
  }
}