import '../cubits/add_cubit.dart';
import '../cubits/expenses_cubit.dart';
import '../cubits/model_cubit.dart';
import '../expense_extractor.dart';
import 'cloud_llm_backend.dart';
import 'local_llm_backend.dart';

/// Builds an AddCubit for whichever engine is currently active.
AddCubit createAddCubit(ModelCubit models, ExpensesCubit expenses) {
  ExpenseExtractor local() =>
      ExpenseExtractor(LocalLlmBackend(models.ensureModel));

  final s = models.state;
  if (s is ModelCloudReady) {
    final backend = CloudLlmBackend(s.config);
    return AddCubit(
      ExpenseExtractor(backend),
      expenses,
      providerLabel: s.config.provider.label,
      fallback: s.fallbackToLocal ? () async => local() : null,
      onDispose: backend.close,
    );
  }
  return AddCubit(local(), expenses);
}