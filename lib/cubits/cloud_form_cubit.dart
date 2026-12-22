import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:http/http.dart' as http;

import '../llm/cloud_providers.dart';
import '../llm/failure_messages.dart';
import '../llm/key_validator.dart';
import '../llm/llm_backend.dart';
import '../llm/llm_settings.dart';
import 'model_cubit.dart';

class CloudFormState {
  const CloudFormState({
    required this.provider,
    required this.model,
    this.savedKey,
    this.typedKey = '',
    this.busy = false,
    this.error,
    this.errorKind,
    this.canSaveAnyway = false,
    this.justSaved = false,
  });

  final CloudProvider provider;
  final String model;
  final String? savedKey;
  final String typedKey;
  final bool busy;
  final String? error;
  final LlmFailureKind? errorKind;
  final bool canSaveAnyway;
  final bool justSaved;

  bool get hasSavedKey => savedKey != null && savedKey!.isNotEmpty;

  /// What was typed, else the stored key.
  String? get effectiveKey {
    final t = typedKey.trim();
    return t.isNotEmpty ? t : savedKey;
  }

  CloudFormState copyWith({
    String? model,
    String? savedKey,
    String? typedKey,
    bool? busy,
    String? error,
    LlmFailureKind? errorKind,
    bool clearError = false,
    bool? canSaveAnyway,
    bool? justSaved,
  }) =>
      CloudFormState(
        provider: provider,
        model: model ?? this.model,
        savedKey: savedKey ?? this.savedKey,
        typedKey: typedKey ?? this.typedKey,
        busy: busy ?? this.busy,
        error: clearError ? null : (error ?? this.error),
        errorKind: clearError ? null : (errorKind ?? this.errorKind),
        canSaveAnyway: clearError ? false : (canSaveAnyway ?? this.canSaveAnyway),
        justSaved: justSaved ?? this.justSaved,
      );
}

class CloudFormCubit extends Cubit<CloudFormState> {
  CloudFormCubit(this._models, this._store, {http.Client? client})
      : _client = client,
        super(CloudFormState(
          provider: _models.settings.provider,
          model: _models.settings.model,
          savedKey: _models.settings.apiKey,
        ));

  final ModelCubit _models;
  final LlmSettingsStore _store;
  final http.Client? _client;

  Future<void> selectProvider(CloudProvider p) async {
    if (p == state.provider || state.busy) return;
    final s = await _store.withProvider(_models.settings, p);
    if (isClosed) return;
    emit(CloudFormState(provider: p, model: s.model, savedKey: s.apiKey));
  }

  void setModel(String m) =>
      emit(state.copyWith(model: m, clearError: true, justSaved: false));

  void setKey(String k) =>
      emit(state.copyWith(typedKey: k, clearError: true, justSaved: false));

  /// Pings the provider with the user's key and model, then saves and
  /// activates cloud mode. [skipTest] is the "Save anyway" path.
  Future<void> testAndSave({bool skipTest = false}) async {
    if (state.busy) return;
    final key = state.effectiveKey;
    final model = state.model.trim();
    if (key == null || key.isEmpty) {
      emit(state.copyWith(error: 'Paste your API key first.'));
      return;
    }
    if (model.isEmpty) {
      emit(state.copyWith(error: 'Choose or type a model name.'));
      return;
    }

    emit(state.copyWith(busy: true, clearError: true));
    final config = CloudConfig(provider: state.provider, model: model, apiKey: key);
    try {
      if (!skipTest) await validateCloudConfig(config, client: _client);
    } on LlmException catch (e) {
      if (isClosed) return;
      emit(state.copyWith(
        busy: false,
        error: describeFailure(e,
            providerLabel: state.provider.label, validating: true),
        errorKind: e.kind,
        canSaveAnyway: e.kind == LlmFailureKind.rateLimited,
      ));
      return;
    } catch (_) {
      if (isClosed) return;
      emit(state.copyWith(busy: false, error: 'I couldn’t verify the key. Try again.'));
      return;
    }

    await _models.useCloud(_models.settings.copyWith(
      provider: state.provider,
      model: model,
      apiKey: key,
    ));
    if (isClosed) return; // the setup screen may already be gone
    emit(CloudFormState(
      provider: state.provider,
      model: model,
      savedKey: key,
      justSaved: true,
    ));
  }

  Future<void> removeKey() async {
    final p = state.provider;
    await _models.removeKey(p);
    final s = await _store.withProvider(_models.settings, p);
    if (isClosed) return;
    emit(CloudFormState(provider: p, model: s.model));
  }
}