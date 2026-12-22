enum CloudProvider {
  gemini(
    id: 'gemini',
    label: 'Google Gemini',
    defaultModel: 'gemini-3.8-flash',
    suggestedModels: [
      'gemini-3.8-flash',
      'gemini-2.5-flash',
      'gemini-2.5-flash-lite',
    ],
    keyHelp: 'aistudio.google.com/apikey',
  ),
  openai(
    id: 'openai',
    label: 'OpenAI',
    defaultModel: 'gpt-4.1-mini',
    suggestedModels: [
      'gpt-4.1-mini',
      'gpt-4.1-nano',
      'gpt-5.4-mini',
      'gpt-5.4-nano',
    ],
    keyHelp: 'platform.openai.com/api-keys',
  ),
  openrouter(
    id: 'openrouter',
    label: 'OpenRouter',
    defaultModel: 'google/gemini-2.5-flash',
    suggestedModels: ['google/gemini-2.5-flash', 'openai/gpt-4.1-mini'],
    keyHelp: 'openrouter.ai/keys',
  );

  const CloudProvider({
    required this.id,
    required this.label,
    required this.defaultModel,
    required this.suggestedModels,
    required this.keyHelp,
  });

  final String id;
  final String label;
  final String defaultModel;
  final List<String> suggestedModels;
  final String keyHelp;

  static CloudProvider? fromId(String? id) {
    for (final p in values) {
      if (p.id == id) return p;
    }
    return null;
  }
}

class CloudConfig {
  const CloudConfig({
    required this.provider,
    required this.model,
    required this.apiKey,
  });
  final CloudProvider provider;
  final String model;
  final String apiKey;

  // Never print the key, even by accident.
  @override
  String toString() => 'CloudConfig(${provider.id}, $model, key: ***)';
}