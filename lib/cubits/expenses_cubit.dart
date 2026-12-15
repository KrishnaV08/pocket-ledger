import 'package:flutter_bloc/flutter_bloc.dart';

import '../expense.dart';
import '../expense_store.dart';

class ExpensesCubit extends Cubit<List<Expense>> {
  ExpensesCubit(ExpenseStore store)
      : _store = store,
        super(store.all());

  final ExpenseStore _store;

  Future<void> addAll(List<Expense> items) async {
    await _store.addAll(items);
    emit(_store.all());
  }

  Future<void> delete(Expense e) async {
    await _store.delete(e.id!);
    emit(_store.all());
  }

  Future<void> restore(Expense e) => addAll([e]);
}