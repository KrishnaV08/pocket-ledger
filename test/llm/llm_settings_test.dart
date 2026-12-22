import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_ledger/llm/cloud_providers.dart';
import 'package:pocket_ledger/llm/llm_settings.dart';

import '../fakes/memory_secret_store.dart';

void main() {
  test('empty storage gives on-device defaults', () async {
    final s = await LlmSettingsStore(MemorySecretStore()).load();
    expect(s.mode, EngineMode.onDevice);
    expect(s.hasKey, isFalse);
    expect(s.model, CloudProvider.gemini.defaultModel);
  });

  test('a saved cloud config round-trips, key included', () async {
    final store = LlmSettingsStore(MemorySecretStore());
    final saved = LlmSettings.defaults().copyWith(
      mode: EngineMode.cloud,
      provider: CloudProvider.openai,
      model: 'gpt-4.1-nano',
      apiKey: 'sk-abc',
    );
    await store.save(saved);

    final s = await store.load();
    expect(s.mode, EngineMode.cloud);
    expect(s.provider, CloudProvider.openai);
    expect(s.model, 'gpt-4.1-nano');
    expect(s.apiKey, 'sk-abc');
  });

  test('each provider keeps its own key and model', () async {
    final store = LlmSettingsStore(MemorySecretStore());
    await store.save(LlmSettings.defaults()
        .copyWith(provider: CloudProvider.gemini, apiKey: 'g-key'));
    await store.save(LlmSettings.defaults()
        .copyWith(provider: CloudProvider.openai, apiKey: 'o-key'));

    final current = await store.load();
    final gemini = await store.withProvider(current, CloudProvider.gemini);
    expect(gemini.apiKey, 'g-key');
    expect(current.apiKey, 'o-key');
  });

  test('cloud mode without a key loads as on-device', () async {
    final mem = MemorySecretStore()..data['llm.mode'] = 'cloud';
    final s = await LlmSettingsStore(mem).load();
    expect(s.mode, EngineMode.onDevice);
  });

  test('removing the key switches the app back to on-device', () async {
    final store = LlmSettingsStore(MemorySecretStore());
    await store.save(LlmSettings.defaults()
        .copyWith(mode: EngineMode.cloud, apiKey: 'g-key'));
    await store.removeKey(CloudProvider.gemini);

    final s = await store.load();
    expect(s.mode, EngineMode.onDevice);
    expect(s.hasKey, isFalse);
  });

  test('an unreadable keystore resets to defaults and flags it', () async {
    final mem = MemorySecretStore()..data['llm.key.gemini'] = 'g-key';
    mem.failReads = true;
    final s = await LlmSettingsStore(mem).load();
    expect(s.keyUnreadable, isTrue);
    expect(s.hasKey, isFalse);
    expect(mem.data, isEmpty);
  });

  test('toString never contains the key', () {
    final s = LlmSettings.defaults().copyWith(apiKey: 'super-secret-key');
    expect(s.toString().contains('super-secret-key'), isFalse);
  });
}