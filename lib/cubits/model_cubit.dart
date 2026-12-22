import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_edge_ai/flutter_edge_ai.dart';

import '../config.dart';
import '../llm/cloud_providers.dart';
import '../llm/llm_settings.dart';

sealed class ModelState {}

class ModelChecking extends ModelState {}

class ModelMissing extends ModelState {
  ModelMissing([this.error]);
  final String? error;
}

class ModelDownloading extends ModelState {
  ModelDownloading(this.progress);
  final double progress; // 0..100
}

/// On-device engine loaded and ready.
class ModelReady extends ModelState {
  ModelReady(this.model, this.loadMs);
  final InferenceModel model;
  final int loadMs;
}

/// BYOK cloud engine ready. The local model is NOT loaded in this state.
class ModelCloudReady extends ModelState {
  ModelCloudReady(this.config, {required this.fallbackToLocal});
  final CloudConfig config;
  final bool fallbackToLocal;
}

class ModelCubit extends Cubit<ModelState> {
  ModelCubit(this._store) : super(ModelChecking());

  final LlmSettingsStore _store;
  LlmSettings _settings = LlmSettings.defaults();
  LlmSettings get settings => _settings;

  InferenceModel? _activeModel;
  Future<InferenceModel>? _loading;
  Future<void>? _closing;

  /// On startup: read saved settings. Cloud mode with a key skips the local
  /// model entirely. Otherwise load the installed model, or show setup.
  Future<void> init() async {
    emit(ModelChecking());
    _settings = await _store.load();
    final cfg = _settings.mode == EngineMode.cloud ? _settings.cloudConfig : null;
    if (cfg != null) {
      emit(ModelCloudReady(cfg, fallbackToLocal: _settings.fallbackToLocal));
      return;
    }
    try {
      emit(await _load());
    } catch (_) {
      emit(ModelMissing(_settings.keyUnreadable
          ? 'Your saved API key couldn’t be read, so it was removed. '
              'Enter it again if you want to use cloud AI.'
          : null));
    }
  }

  Future<InferenceModel> _openActiveModel() async {
    await _closing;
    final model = await FlutterEdgeAi.getActiveModel(
      maxTokens: 1024,
      preferredBackend: PreferredBackend.gpu,
    );
    _activeModel = model;
    return model;
  }

  Future<ModelReady> _load() async {
    final sw = Stopwatch()..start();
    final model = await _openActiveModel();
    return ModelReady(model, sw.elapsedMilliseconds);
  }

  // ------------------------------------------------------- engine switching

  /// Saves [s] as the active cloud engine and frees the local model's RAM.
  Future<void> useCloud(LlmSettings s) async {
    _settings = s.copyWith(mode: EngineMode.cloud);
    await _store.save(_settings);
    await releaseLocal();
    final cfg = _settings.cloudConfig;
    if (cfg == null || isClosed) return;
    emit(ModelCloudReady(cfg, fallbackToLocal: _settings.fallbackToLocal));
  }

  /// Switches back to the local model. If it isn't downloaded, the app shows
  /// the setup screen. (Settings keeps showing the cloud state meanwhile.)
  Future<void> useOnDevice() async {
    _settings = _settings.copyWith(mode: EngineMode.onDevice);
    await _store.save(_settings);
    try {
      final ready = await _load();
      if (!isClosed) emit(ready);
    } catch (_) {
      if (!isClosed) {
        emit(ModelMissing('The on-device model isn’t downloaded yet. Download '
            'it to use AI offline, or go back to your own API key.'));
      }
    }
  }

  Future<void> setFallback(bool value) async {
    _settings = _settings.copyWith(fallbackToLocal: value);
    await _store.save(_settings);
    final s = state;
    if (s is ModelCloudReady) {
      emit(ModelCloudReady(s.config, fallbackToLocal: value));
    }
  }

  Future<void> removeKey(CloudProvider p) async {
    final s = state;
    final wasActive = s is ModelCloudReady && s.config.provider == p;
    await _store.removeKey(p);
    _settings = await _store.load();
    if (wasActive) await useOnDevice();
  }

  /// Frees the loaded LLM (cloud mode doesn't need it).
  Future<void> releaseLocal() async {
    try {
      await _loading;
    } catch (_) {}
    await releaseForCamera();
  }

  // ---------------------------------------------------------- camera / reuse

  /// Releases the loaded LLM before launching the external camera so Android
  /// has enough headroom and does not kill the app under memory pressure.
  Future<void> releaseForCamera() async {
    final model = _activeModel;
    if (model == null) return;
    _activeModel = null;
    final closing = model.close();
    _closing = closing;
    try {
      await closing;
    } finally {
      if (identical(_closing, closing)) _closing = null;
    }
  }

  /// Returns the local model, reloading it if it was released.
  /// Throws if no model is installed.
  Future<InferenceModel> ensureModel() async {
    await _closing;
    final existing = _activeModel;
    if (existing != null) return existing;
    final inFlight = _loading;
    if (inFlight != null) return inFlight;

    final future = _openActiveModel();
    _loading = future;
    try {
      final model = await future;
      // Only refresh on-device state. In cloud mode a fallback load must NOT
      // flip the app's active engine.
      if (!isClosed && state is ModelReady) emit(ModelReady(model, 0));
      return model;
    } finally {
      if (identical(_loading, future)) _loading = null;
    }
  }

  /// Reloads the model in the background after returning from the camera.
  void warmUp() {
    if (isClosed ||
        _activeModel != null ||
        _loading != null ||
        state is! ModelReady) {
      return;
    }
    unawaited(ensureModel().then<void>((_) {}, onError: (_) {}));
  }

  Future<void> download() async {
    emit(ModelDownloading(0));
    try {
      await FlutterEdgeAi.installModel(
        modelType: ModelType.gemmaIt,
        fileType: ModelFileType.litertlm,
      )
          .fromNetwork(modelUrl)
          .withProgress((p) => emit(ModelDownloading(p.toDouble())))
          .install();
      _settings = _settings.copyWith(mode: EngineMode.onDevice);
      await _store.save(_settings);
      emit(await _load());
    } catch (e) {
      emit(ModelMissing('Download failed. Check your connection and retry.'));
    }
  }

  @override
  Future<void> close() async {
    await _closing;
    final model = _activeModel;
    _activeModel = null;
    await model?.close();
    return super.close();
  }
}