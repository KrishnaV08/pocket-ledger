import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'cloud_providers.dart';
import 'llm_backend.dart';
import 'schema_sanitizer.dart';

class _Req {
  _Req(this.uri, this.headers, this.body);
  final Uri uri;
  final Map<String, String> headers;
  final String body;
}

class CloudLlmBackend implements LlmBackend {
  CloudLlmBackend(
    this.config, {
    http.Client? client,
    this.timeout = const Duration(seconds: 30),
  })  : _client = client ?? http.Client(),
        _ownsClient = client == null;

  final CloudConfig config;
  final Duration timeout;
  final http.Client _client;
  final bool _ownsClient;

  @override
  String get id => config.provider.id;
  @override
  bool get isOnDevice => false;
  @override
  bool get supportsMultiItem => true;

  void close() {
    if (_ownsClient) _client.close();
  }

  @override
  Future<String> completeJson({
    required String systemPrompt,
    required String userMessage,
    required Map<String, dynamic> jsonSchema,
  }) async {
    if (config.model.trim().isEmpty) {
      throw const LlmException(LlmFailureKind.unsupported, 'Choose a model first.');
    }
    final req = config.provider == CloudProvider.gemini
        ? _gemini(systemPrompt, userMessage, jsonSchema)
        : _chatCompletions(systemPrompt, userMessage, jsonSchema);

    http.Response res;
    try {
      res = await _client
          .post(req.uri, headers: req.headers, body: req.body)
          .timeout(timeout);
    } on TimeoutException {
      throw const LlmException(
          LlmFailureKind.timeout, 'The provider took too long to answer.');
    } on IOException {
      throw const LlmException(LlmFailureKind.offline, 'No internet connection.');
    } on http.ClientException {
      throw const LlmException(LlmFailureKind.offline, 'No internet connection.');
    }

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw _httpError(res.statusCode, res.body);
    }
    try {
      final json = jsonDecode(res.body);
      if (json is! Map) throw const FormatException('not an object');
      return config.provider == CloudProvider.gemini
          ? _readGemini(json)
          : _readChatCompletions(json);
    } on LlmException {
      rethrow;
    } on FormatException {
      throw const LlmException(
          LlmFailureKind.badResponse, 'The provider sent an unreadable reply.');
    } on TypeError {
      throw const LlmException(
          LlmFailureKind.badResponse, 'The provider sent an unexpected reply.');
    }
  }

  // ------------------------------------------------------------ requests

  _Req _gemini(String system, String user, Map<String, dynamic> schema) {
    final model = config.model.trim().replaceFirst(RegExp(r'^models/'), '');
    return _Req(
      Uri.https('generativelanguage.googleapis.com',
          '/v1beta/models/$model:generateContent'),
      {
        'Content-Type': 'application/json',
        'x-goog-api-key': config.apiKey,
      },
      jsonEncode({
        'systemInstruction': {
          'parts': [
            {'text': system}
          ]
        },
        'contents': [
          {
            'role': 'user',
            'parts': [
              {'text': user}
            ]
          }
        ],
        'generationConfig': {
          'responseFormat': {
            'text': {
              'mimeType': 'APPLICATION_JSON',
              'schema': sanitizeSchema(schema, geminiSchemaKeywords),
            }
          }
        },
      }),
    );
  }

  _Req _chatCompletions(String system, String user, Map<String, dynamic> schema) {
    final router = config.provider == CloudProvider.openrouter;
    return _Req(
      router
          ? Uri.https('openrouter.ai', '/api/v1/chat/completions')
          : Uri.https('api.openai.com', '/v1/chat/completions'),
      {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${config.apiKey}',
      },
      jsonEncode({
        'model': config.model.trim(),
        'messages': [
          {'role': 'system', 'content': system},
          {'role': 'user', 'content': user},
        ],
        'response_format': {
          'type': 'json_schema',
          'json_schema': {
            'name': 'expenses',
            'strict': true,
            'schema': sanitizeSchema(schema, strictSchemaKeywords),
          },
        },
        // OpenRouter: only route to models that honor the schema.
        if (router) 'provider': {'require_parameters': true},
      }),
    );
  }

  // ----------------------------------------------------------- responses

  String _readGemini(Map json) {
    final feedback = json['promptFeedback'];
    if (feedback is Map && feedback['blockReason'] != null) {
      throw const LlmException(
          LlmFailureKind.badResponse, 'The provider blocked this request.');
    }
    final cands = json['candidates'];
    if (cands is! List || cands.isEmpty || cands.first is! Map) {
      throw const LlmException(
          LlmFailureKind.badResponse, 'The provider returned no answer.');
    }
    final cand = cands.first as Map;
    final finish = cand['finishReason'];
    if (finish != null && finish != 'STOP') {
      throw LlmException(
          LlmFailureKind.badResponse, 'The answer stopped early ($finish).');
    }
    final content = cand['content'];
    final parts = content is Map ? content['parts'] : null;
    final text = parts is List
        ? parts
            .whereType<Map>()
            .where((p) => p['thought'] != true)
            .map((p) => p['text'])
            .whereType<String>()
            .join()
        : '';
    if (text.trim().isEmpty) {
      throw const LlmException(
          LlmFailureKind.badResponse, 'The provider returned an empty answer.');
    }
    return text;
  }

  String _readChatCompletions(Map json) {
    // OpenRouter can report upstream failures inside an HTTP 200 body.
    final err = json['error'];
    if (err is Map) {
      final code = err['code'];
      throw _httpError(code is int ? code : 502, jsonEncode(json));
    }
    final choices = json['choices'];
    if (choices is! List || choices.isEmpty || choices.first is! Map) {
      throw const LlmException(
          LlmFailureKind.badResponse, 'The provider returned no answer.');
    }
    final choice = choices.first as Map;
    final msg = choice['message'];
    if (msg is! Map) {
      throw const LlmException(
          LlmFailureKind.badResponse, 'The provider returned no message.');
    }
    final refusal = msg['refusal'];
    if (refusal is String && refusal.isNotEmpty) {
      throw const LlmException(
          LlmFailureKind.badResponse, 'The model declined to answer.');
    }
    if (choice['finish_reason'] == 'length') {
      throw const LlmException(
          LlmFailureKind.badResponse, 'The answer was cut off.');
    }
    final content = msg['content'];
    if (content is! String || content.trim().isEmpty) {
      throw const LlmException(
          LlmFailureKind.badResponse, 'The provider returned an empty answer.');
    }
    return content;
  }

  // -------------------------------------------------------------- errors

  LlmException _httpError(int status, String body) {
    final info = _errorInfo(body);
    final detail = info.message.isEmpty ? '' : ' (${info.message})';

    if (status == 401 || status == 403) {
      return LlmException(
          LlmFailureKind.invalidKey, 'The provider rejected this API key$detail');
    }
    if (status == 400) {
      // Gemini reports a bad key as 400, not 401.
      if (info.reason == 'API_KEY_INVALID' ||
          info.message.toLowerCase().contains('api key not valid')) {
        return LlmException(
            LlmFailureKind.invalidKey, 'The provider rejected this API key$detail');
      }
      return LlmException(
          LlmFailureKind.unsupported, 'The provider rejected the request$detail');
    }
    if (status == 402 || status == 429) {
      final noCredit = status == 402 || info.code == 'insufficient_quota';
      return LlmException(
        LlmFailureKind.rateLimited,
        noCredit
            ? 'This account has no remaining credit or quota$detail'
            : 'Rate limit reached$detail',
      );
    }
    if (status == 404) {
      return LlmException(LlmFailureKind.unsupported,
          'Model "${config.model}" was not found$detail');
    }
    if (status == 408) {
      return const LlmException(
          LlmFailureKind.timeout, 'The provider took too long to answer.');
    }
    return LlmException(LlmFailureKind.badResponse,
        'The provider had a problem (HTTP $status)$detail');
  }

  ({String message, String? reason, String? code}) _errorInfo(String body) {
    try {
      final j = jsonDecode(body);
      final e = j is Map ? j['error'] : null;
      if (e is Map) {
        String? reason;
        final details = e['details'];
        if (details is List) {
          for (final d in details) {
            if (d is Map && d['reason'] is String) {
              reason = d['reason'] as String;
              break;
            }
          }
        }
        return (
          message: _clip('${e['message'] ?? ''}'),
          reason: reason,
          code: e['code']?.toString(),
        );
      }
    } catch (_) {}
    return (message: _clip(body), reason: null, code: null);
  }

  /// Providers sometimes echo a (partly masked) key in error text.
  String _clip(String s) {
    var t = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (config.apiKey.length >= 8) t = t.replaceAll(config.apiKey, '***');
    return t.length > 200 ? '${t.substring(0, 200)}…' : t;
  }
}