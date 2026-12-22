import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'cloud_providers.dart';

enum EngineMode { onDevice, cloud }

class LlmSettings {
  const LlmSettings({
    required this.mode,
    required this.provider,
    required this.model,
    required this.fallbackToLocal,
    this.apiKey,
    this.keyUnreadable = false,
  });

  factory LlmSettings.defaults({bool keyUnreadable = false}) => LlmSettings(
        mode: EngineMode.onDevice,
        provider: CloudProvider.gemini,
        model: CloudProvider.gemini.defaultModel,
        fallbackToLocal: true,
        keyUnreadable: keyUnreadable,
      );

  final EngineMode mode;
  final CloudProvider provider;
  final String model;
  final String? apiKey;
  final bool fallbackToLocal;

  /// True when stored secrets couldn't be decrypted and were reset.
  final bool keyUnreadable;

  bool get hasKey => apiKey != null && apiKey!.isNotEmpty;

  CloudConfig? get cloudConfig => hasKey
      ? CloudConfig(provider: provider, model: model, apiKey: apiKey!)
      : null;

  LlmSettings copyWith({
    EngineMode? mode,
    CloudProvider? provider,
    String? model,
    String? apiKey,
    bool clearKey = false,
    bool? fallbackToLocal,
  }) =>
      LlmSettings(
        mode: mode ?? this.mode,
        provider: provider ?? this.provider,
        model: model ?? this.model,
        apiKey: clearKey ? null : (apiKey ?? this.apiKey),
        fallbackToLocal: fallbackToLocal ?? this.fallbackToLocal,
      );

  @override
  String toString() =>
      'LlmSettings(${mode.name}, ${provider.id}, $model, key: ${hasKey ? '***' : 'none'})';
}

abstract class SecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
  Future<void> deleteAll();
}

class FlutterSecretStore implements SecretStore {
  FlutterSecretStore([FlutterSecureStorage? storage])
      : _s = storage ?? FlutterSecureStorage();
  final FlutterSecureStorage _s;

  @override
  Future<String?> read(String key) => _s.read(key: key);
  @override
  Future<void> write(String key, String value) => _s.write(key: key, value: value);
  @override
  Future<void> delete(String key) => _s.delete(key: key);
  @override
  Future<void> deleteAll() => _s.deleteAll();
}

class LlmSettingsStore {
  LlmSettingsStore(this._s);
  final SecretStore _s;

  static const _kMode = 'llm.mode';
  static const _kProvider = 'llm.provider';
  static const _kFallback = 'llm.fallback';
  static String _kModel(CloudProvider p) => 'llm.model.${p.id}';
  static String _kKey(CloudProvider p) => 'llm.key.${p.id}';

  /// Never throws. If the keystore can't be read (for example after a
  /// restore onto a new phone), secrets are wiped and defaults returned.
  Future<LlmSettings> load() async {
    try {
      final provider =
          CloudProvider.fromId(await _s.read(_kProvider)) ?? CloudProvider.gemini;
      final fallback = (await _s.read(_kFallback)) != 'false';
      final wantsCloud = (await _s.read(_kMode)) == 'cloud';
      final base = await _forProvider(provider, fallback);
      return base.hasKey && wantsCloud
          ? base.copyWith(mode: EngineMode.cloud)
          : base;
    } catch (_) {
      try {
        await _s.deleteAll();
      } catch (_) {}
      return LlmSettings.defaults(keyUnreadable: true);
    }
  }

  /// Settings for [provider]: its own saved model and key, if any.
  Future<LlmSettings> withProvider(LlmSettings current, CloudProvider provider) async {
    final s = await _forProvider(provider, current.fallbackToLocal);
    return s.copyWith(mode: current.mode);
  }

  Future<LlmSettings> _forProvider(CloudProvider p, bool fallback) async {
    final model = await _s.read(_kModel(p));
    final key = await _s.read(_kKey(p));
    return LlmSettings(
      mode: EngineMode.onDevice,
      provider: p,
      model: (model == null || model.trim().isEmpty) ? p.defaultModel : model,
      apiKey: (key == null || key.isEmpty) ? null : key,
      fallbackToLocal: fallback,
    );
  }

  Future<void> save(LlmSettings s) async {
    await _s.write(_kMode, s.mode == EngineMode.cloud ? 'cloud' : 'onDevice');
    await _s.write(_kProvider, s.provider.id);
    await _s.write(_kFallback, s.fallbackToLocal.toString());
    await _s.write(_kModel(s.provider), s.model.trim());
    if (s.hasKey) await _s.write(_kKey(s.provider), s.apiKey!);
  }

  Future<void> removeKey(CloudProvider p) async {
    await _s.delete(_kKey(p));
    if ((await _s.read(_kProvider)) == p.id) {
      await _s.write(_kMode, 'onDevice');
    }
  }
}