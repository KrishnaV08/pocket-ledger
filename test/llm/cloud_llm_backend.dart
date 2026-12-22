import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocket_ledger/llm/cloud_llm_backend.dart';
import 'package:pocket_ledger/llm/cloud_providers.dart';
import 'package:pocket_ledger/llm/llm_backend.dart';

const _key = 'test-key-1234567890';
const _schema = <String, dynamic>{
  'type': 'object',
  'properties': {
    'a': {'type': 'number', 'minimum': 0},
    'b': {'type': 'string', 'maxLength': 5},
  },
  'required': ['a', 'b'],
  'additionalProperties': false,
};

CloudLlmBackend _backend(
  CloudProvider p,
  Future<http.Response> Function(http.Request) handler, {
  Duration timeout = const Duration(seconds: 5),
}) =>
    CloudLlmBackend(
      CloudConfig(provider: p, model: p.defaultModel, apiKey: _key),
      client: MockClient(handler),
      timeout: timeout,
    );

Future<String> _call(CloudLlmBackend b) => b.completeJson(
      systemPrompt: 'sys',
      userMessage: 'user',
      jsonSchema: _schema,
    );

http.Response _json(int code, Object body) => http.Response(
      jsonEncode(body),
      code,
      headers: {'content-type': 'application/json'},
    );

Future<LlmException> _failure(CloudLlmBackend b) async {
  try {
    await _call(b);
  } on LlmException catch (e) {
    return e;
  }
  fail('expected an LlmException');
}

void main() {
  group('gemini', () {
    test('sends the documented request shape and reads the text', () async {
      late http.Request seen;
      final b = _backend(CloudProvider.gemini, (req) async {
        seen = req;
        return _json(200, {
          'candidates': [
            {
              'finishReason': 'STOP',
              'content': {
                'parts': [
                  {'text': '{"a":1,"b":"x"}'}
                ]
              }
            }
          ]
        });
      });
      expect(await _call(b), '{"a":1,"b":"x"}');

      expect(seen.url.host, 'generativelanguage.googleapis.com');
      expect(seen.url.path, contains('generateContent'));
      expect(seen.headers['x-goog-api-key'], _key);
      expect(seen.headers.containsKey('Authorization'), isFalse);
      final body = jsonDecode(seen.body) as Map;
      final fmt = (body['generationConfig'] as Map)['responseFormat'] as Map;
      expect((fmt['text'] as Map)['mimeType'], 'APPLICATION_JSON');
      expect(seen.body.contains('maxLength'), isFalse); // unsupported by Gemini
      expect(seen.body.contains('minimum'), isTrue); // supported, kept
    });

    test('a 400 API_KEY_INVALID is an invalid key, not a bad request', () async {
      final b = _backend(CloudProvider.gemini, (_) async => _json(400, {
            'error': {
              'code': 400,
              'message': 'API key not valid. Please pass a valid API key.',
              'status': 'INVALID_ARGUMENT',
              'details': [
                {'reason': 'API_KEY_INVALID'}
              ],
            }
          }));
      expect((await _failure(b)).kind, LlmFailureKind.invalidKey);
    });

    test('any other 400 is a rejected request', () async {
      final b = _backend(CloudProvider.gemini, (_) async => _json(400, {
            'error': {'code': 400, 'message': 'Bad schema', 'status': 'INVALID_ARGUMENT'}
          }));
      final e = await _failure(b);
      expect(e.kind, LlmFailureKind.unsupported);
      expect(e.retryable, isFalse);
    });

    test('a blocked prompt is a bad response', () async {
      final b = _backend(CloudProvider.gemini, (_) async => _json(200, {
            'promptFeedback': {'blockReason': 'SAFETY'}
          }));
      expect((await _failure(b)).kind, LlmFailureKind.badResponse);
    });
  });

  group('openai', () {
    test('sends a strict json_schema request and reads the content', () async {
      late http.Request seen;
      final b = _backend(CloudProvider.openai, (req) async {
        seen = req;
        return _json(200, {
          'choices': [
            {
              'finish_reason': 'stop',
              'message': {'content': '{"a":1,"b":"x"}'}
            }
          ]
        });
      });
      expect(await _call(b), '{"a":1,"b":"x"}');

      expect(seen.url.host, 'api.openai.com');
      expect(seen.headers['Authorization'], 'Bearer $_key');
      final body = jsonDecode(seen.body) as Map;
      final rf = body['response_format'] as Map;
      expect(rf['type'], 'json_schema');
      expect((rf['json_schema'] as Map)['strict'], true);
      expect(seen.body.contains('maxLength'), isFalse);
      expect(seen.body.contains('minimum'), isFalse);
      expect(body.containsKey('provider'), isFalse);
    });

    test('401 is an invalid key and the key never appears in the message', () async {
      final b = _backend(CloudProvider.openai, (_) async => _json(401, {
            'error': {'message': 'Incorrect API key provided: $_key.'}
          }));
      final e = await _failure(b);
      expect(e.kind, LlmFailureKind.invalidKey);
      expect(e.message.contains(_key), isFalse);
    });

    test('429 insufficient_quota says there is no credit', () async {
      final b = _backend(CloudProvider.openai, (_) async => _json(429, {
            'error': {'message': 'You exceeded your quota', 'code': 'insufficient_quota'}
          }));
      final e = await _failure(b);
      expect(e.kind, LlmFailureKind.rateLimited);
      expect(e.message, contains('no remaining credit'));
    });

    test('a refusal is a retryable bad response', () async {
      final b = _backend(CloudProvider.openai, (_) async => _json(200, {
            'choices': [
              {
                'message': {'content': null, 'refusal': 'I cannot help with that'}
              }
            ]
          }));
      final e = await _failure(b);
      expect(e.kind, LlmFailureKind.badResponse);
      expect(e.retryable, isTrue);
    });

    test('a 503 is a retryable bad response', () async {
      final b = _backend(CloudProvider.openai, (_) async => _json(503, {'error': {}}));
      expect((await _failure(b)).retryable, isTrue);
    });
  });

  group('openrouter', () {
    test('uses its own host and requires parameter support', () async {
      late http.Request seen;
      final b = _backend(CloudProvider.openrouter, (req) async {
        seen = req;
        return _json(200, {
          'choices': [
            {'message': {'content': '{"a":1,"b":"x"}'}}
          ]
        });
      });
      await _call(b);
      expect(seen.url.host, 'openrouter.ai');
      final body = jsonDecode(seen.body) as Map;
      expect((body['provider'] as Map)['require_parameters'], true);
    });

    test('an error inside a 200 body is mapped by its code', () async {
      final b = _backend(CloudProvider.openrouter, (_) async => _json(200, {
            'error': {'code': 429, 'message': 'upstream busy'}
          }));
      expect((await _failure(b)).kind, LlmFailureKind.rateLimited);
    });
  });

  group('network', () {
    test('a socket error is offline', () async {
      final b = _backend(CloudProvider.openai,
          (_) async => throw const SocketException('no route'));
      expect((await _failure(b)).kind, LlmFailureKind.offline);
    });

    test('a slow provider times out', () async {
      final b = _backend(
        CloudProvider.openai,
        (_) => Completer<http.Response>().future, // never answers
        timeout: const Duration(milliseconds: 30),
      );
      expect((await _failure(b)).kind, LlmFailureKind.timeout);
    });
  });
}