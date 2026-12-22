import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_ledger/llm/schema_sanitizer.dart';

void main() {
  final schema = <String, dynamic>{
    'type': 'object',
    'properties': {
      'amount': {'type': 'number', 'minimum': 0, 'maximum': 100},
      'note': {'type': 'string', 'maxLength': 40},
      // a property NAMED like a keyword must survive
      'maximum': {'type': 'integer', 'minimum': 1},
      'list': {
        'type': 'array',
        'minItems': 1,
        'maxItems': 3,
        'items': {
          'type': 'object',
          'properties': {'x': {'type': 'string', 'maxLength': 5}},
          'required': ['x'],
          'additionalProperties': false,
        },
      },
    },
    'required': ['amount'],
    'additionalProperties': false,
  };

  test('strict set removes bounds and maxLength at every level', () {
    final out = sanitizeSchema(schema, strictSchemaKeywords).toString();
    expect(out.contains('maxLength'), isFalse);
    expect(out.contains('minimum'), isFalse);
    expect(out.contains('minItems'), isFalse);
    expect(out.contains('additionalProperties'), isTrue);
  });

  test('gemini set keeps bounds but drops maxLength', () {
    final out = sanitizeSchema(schema, geminiSchemaKeywords);
    final props = out['properties'] as Map;
    expect((props['amount'] as Map)['minimum'], 0);
    expect((props['note'] as Map).containsKey('maxLength'), isFalse);
    expect(((props['list'] as Map)['maxItems']), 3);
  });

  test('property names that look like keywords are kept', () {
    final out = sanitizeSchema(schema, strictSchemaKeywords);
    expect((out['properties'] as Map).containsKey('maximum'), isTrue);
  });
}