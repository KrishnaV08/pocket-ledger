import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pocket_ledger/receipt_parser.dart';

import '../draft.dart';
import '../expense.dart';
import '../expense_extractor.dart';
import '../llm/failure_messages.dart';
import '../llm/llm_backend.dart';
import 'expenses_cubit.dart';

sealed class AddState {
  const AddState();
}

class AddIdle extends AddState {
  const AddIdle({this.error, this.errorKind});
  final String? error;
  final LlmFailureKind? errorKind;
}

class AddThinking extends AddState {
  /// [providerLabel] is null when running on-device.
  const AddThinking(this.text, {this.providerLabel});
  final String text;
  final String? providerLabel;
}

class AddReview extends AddState {
  const AddReview(
    this.drafts, {
    this.latencyMs,
    this.fromAi = false,
    this.notice,
  });
  final List<Draft> drafts;
  final int? latencyMs;
  final bool fromAi;
  final String? notice;
}

class AddSaved extends AddState {
  const AddSaved(this.count);
  final int count;
}

class AddCubit extends Cubit<AddState> {
  AddCubit(
    this._extractor,
    this._expenses, {
    this.providerLabel,
    this.fallback,
    this.onDispose,
  }) : super(const AddIdle());

  final ExpenseExtractor _extractor;
  final ExpensesCubit _expenses;

  /// Cloud provider name, or null when the on-device model is in use.
  final String? providerLabel;

  /// Builds the on-device extractor used when the cloud is unreachable.
  /// Null disables fallback.
  final Future<ExpenseExtractor?> Function()? fallback;
  final VoidCallback? onDispose;
  int _nextId = 0;

  Draft _fromExpense(Expense e) => Draft(
        id: _nextId++,
        amount: e.amount,
        category: e.category,
        description: e.description,
        date: e.date,
      );

  Draft _blank() {
    final n = DateTime.now();
    return Draft(
      id: _nextId++,
      amount: 0,
      category: 'other',
      description: '',
      date: DateTime(n.year, n.month, n.day),
    );
  }

  AddReview _review(ExtractionResult r, {String? notice}) => AddReview(
        r.expenses.map(_fromExpense).toList(),
        latencyMs: r.latencyMs,
        fromAi: true,
        notice: notice,
      );

  Future<void> submit(String text) async {
    final t = text.trim();
    if (t.isEmpty) return;
    // Cheap check before spending seconds of model time.
    if (!RegExp(r'\d').hasMatch(t)) {
      emit(const AddIdle(error: 'Include an amount, like “450 groceries”.'));
      return;
    }
    emit(AddThinking(t, providerLabel: providerLabel));
    try {
      final r = await _extractor.extract(t);
      if (isClosed) return;
      emit(_review(r));
    } on LlmException catch (e) {
      if (isClosed) return;
      if (_canFallBack(e) && await _tryFallback(t, e)) return;
      if (isClosed) return;
      emit(AddIdle(
        error: describeFailure(e, providerLabel: providerLabel),
        errorKind: e.kind,
      ));
    } catch (e) {
      if (kDebugMode) debugPrint('extract failed: ${e.runtimeType}');
      if (isClosed) return;
      emit(const AddIdle(error: genericFailure));
    }
  }

  /// Only "can't reach the provider" falls back. A rejected key or an empty
  /// account must be shown to the user, not hidden.
  bool _canFallBack(LlmException e) =>
      fallback != null &&
      (e.kind == LlmFailureKind.offline || e.kind == LlmFailureKind.timeout);

  Future<bool> _tryFallback(String t, LlmException cause) async {
    try {
      final local = await fallback!();
      if (local == null || isClosed) return false;
      emit(AddThinking(t)); // now on-device, so the privacy text flips
      final r = await local.extract(t);
      if (isClosed) return true;
      emit(_review(
        r,
        notice: cause.kind == LlmFailureKind.offline
            ? 'You were offline, so I used the on-device model.'
            : 'The cloud AI didn’t respond, so I used the on-device model.',
      ));
      return true;
    } catch (e) {
      // e.g. the local model isn't downloaded: show the original cloud error.
      if (kDebugMode) debugPrint('local fallback failed: ${e.runtimeType}');
      return false;
    }
  }

  void backToInput() => emit(const AddIdle());

  void startManual() => emit(AddReview([_blank()]));

  void addBlank() {
    final s = state;
    if (s is! AddReview) return;
    emit(AddReview([...s.drafts, _blank()],
        latencyMs: s.latencyMs, fromAi: s.fromAi, notice: s.notice));
  }

  void edit(int id, Draft Function(Draft) change) {
    final s = state;
    if (s is! AddReview) return;
    emit(AddReview(
      s.drafts.map((d) => d.id == id ? change(d) : d).toList(),
      latencyMs: s.latencyMs,
      fromAi: s.fromAi,
      notice: s.notice,
    ));
  }

  void remove(int id) {
    final s = state;
    if (s is! AddReview) return;
    final left = s.drafts.where((d) => d.id != id).toList();
    if (left.isEmpty) {
      emit(const AddIdle());
    } else {
      emit(AddReview(left,
          latencyMs: s.latencyMs, fromAi: s.fromAi, notice: s.notice));
    }
  }

  Future<void> save() async {
    final s = state;
    if (s is! AddReview || !s.drafts.every((d) => d.valid)) return;
    await _expenses.addAll(s.drafts.map((d) => d.toExpense()).toList());
    if (isClosed) return;
    emit(AddSaved(s.drafts.length));
  }

  /// Receipts skip the language model: parse with rules, let the user confirm.
  /// This is why receipts never reach a cloud provider.
  void submitReceipt(String ocrText) {
    final r = parseReceipt(ocrText);
    emit(AddReview([
      Draft(
        id: _nextId++,
        amount: r.amount ?? 0, // 0 = amount field autofocuses for the user
        category: r.category,
        description: r.merchant,
        date: r.date,
      ),
    ]));
  }

  @override
  Future<void> close() {
    onDispose?.call();
    return super.close();
  }
}