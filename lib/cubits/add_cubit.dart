import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../draft.dart';
import '../expense.dart';
import '../expense_extractor.dart';
import 'expenses_cubit.dart';

sealed class AddState {
  const AddState();
}

class AddIdle extends AddState {
  const AddIdle({this.error});
  final String? error;
}

class AddThinking extends AddState {
  const AddThinking(this.text);
  final String text;
}

class AddReview extends AddState {
  const AddReview(this.drafts, {this.latencyMs, this.fromAi = false});
  final List<Draft> drafts;
  final int? latencyMs;
  final bool fromAi;
}

class AddSaved extends AddState {
  const AddSaved(this.count);
  final int count;
}

class AddCubit extends Cubit<AddState> {
  AddCubit(this._extractor, this._expenses) : super(const AddIdle());

  final ExpenseExtractor _extractor;
  final ExpensesCubit _expenses;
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

  Future<void> submit(String text) async {
    final t = text.trim();
    if (t.isEmpty) return;
    // Cheap check before spending seconds of model time.
    if (!RegExp(r'\d').hasMatch(t)) {
      emit(const AddIdle(error: 'Include an amount, like “450 groceries”.'));
      return;
    }
    emit(AddThinking(t));
    try {
      final r = await _extractor.extract(t);
      if (isClosed) return;
      emit(AddReview(
        r.expenses.map(_fromExpense).toList(),
        latencyMs: r.latencyMs,
        fromAi: true,
      ));
    } catch (e) {
      debugPrint('extract failed: $e');
      if (isClosed) return;
      emit(const AddIdle(
        error: 'I couldn’t understand that one. Rephrase it, or add it manually.',
      ));
    }
  }

  void backToInput() => emit(const AddIdle());

  void startManual() => emit(AddReview([_blank()]));

  void addBlank() {
    final s = state;
    if (s is! AddReview) return;
    emit(AddReview([...s.drafts, _blank()],
        latencyMs: s.latencyMs, fromAi: s.fromAi));
  }

  void edit(int id, Draft Function(Draft) change) {
    final s = state;
    if (s is! AddReview) return;
    emit(AddReview(
      s.drafts.map((d) => d.id == id ? change(d) : d).toList(),
      latencyMs: s.latencyMs,
      fromAi: s.fromAi,
    ));
  }

  void remove(int id) {
    final s = state;
    if (s is! AddReview) return;
    final left = s.drafts.where((d) => d.id != id).toList();
    if (left.isEmpty) {
      emit(const AddIdle());
    } else {
      emit(AddReview(left, latencyMs: s.latencyMs, fromAi: s.fromAi));
    }
  }

  Future<void> save() async {
    final s = state;
    if (s is! AddReview || !s.drafts.every((d) => d.valid)) return;
    await _expenses.addAll(s.drafts.map((d) => d.toExpense()).toList());
    if (isClosed) return;
    emit(AddSaved(s.drafts.length));
  }
}