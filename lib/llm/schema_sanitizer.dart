/// Keywords every strict structured-output mode understands.
const strictSchemaKeywords = {
  'type', 'properties', 'required', 'items', 'enum', 'additionalProperties',
};

/// Gemini's documented subset also supports numeric and array bounds.
const geminiSchemaKeywords = {
  ...strictSchemaKeywords,
  'minimum', 'maximum', 'minItems', 'maxItems',
};

/// Drops schema keywords a provider may reject. Property NAMES are kept even
/// if they collide with a keyword. Safe because parseExpenses() re-validates
/// every value on our side.
Map<String, dynamic> sanitizeSchema(
  Map<String, dynamic> schema,
  Set<String> allowed,
) =>
    _clean(schema, allowed) as Map<String, dynamic>;

dynamic _clean(dynamic node, Set<String> allowed) {
  if (node is! Map) return node;
  final out = <String, dynamic>{};
  node.forEach((k, v) {
    final key = k as String;
    if (!allowed.contains(key)) return;
    if (key == 'properties' && v is Map) {
      out[key] = {
        for (final e in v.entries) e.key: _clean(e.value, allowed),
      };
    } else if (key == 'items') {
      out[key] = _clean(v, allowed);
    } else {
      out[key] = v; // type, required, enum, additionalProperties, bounds
    }
  });
  return out;
}