import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_edge_ai/flutter_edge_ai.dart';

import '../config.dart';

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

class ModelReady extends ModelState {
  ModelReady(this.model, this.loadMs);
  final InferenceModel model;
  final int loadMs;
}

class ModelCubit extends Cubit<ModelState> {
  ModelCubit() : super(ModelChecking());

  /// On startup: try to load an installed model. If that fails, show setup.
  Future<void> init() async {
    emit(ModelChecking());
    try {
      emit(await _load());
    } catch (_) {
      emit(ModelMissing());
    }
  }

  Future<ModelReady> _load() async {
    final sw = Stopwatch()..start();
    final model = await FlutterEdgeAi.getActiveModel(
      maxTokens: 1024,
      preferredBackend: PreferredBackend.gpu,
    );
    return ModelReady(model, sw.elapsedMilliseconds);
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
      emit(await _load());
    } catch (e) {
      emit(ModelMissing('Download failed. Check your connection and retry.'));
    }
  }

  @override
  Future<void> close() {
    final s = state;
    if (s is ModelReady) s.model.close();
    return super.close();
  }
}