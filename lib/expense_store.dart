import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';

import 'expense.dart';

class ExpenseStore {
  ExpenseStore._(this._box);
  final Box<String> _box;

  static Future<ExpenseStore> open() async {
    await Hive.initFlutter();
    return ExpenseStore._(await Hive.openBox<String>('expenses'));
  }

  ValueListenable<Box<String>> get listenable => _box.listenable();

  List<Expense> all() {
    final list = _box.keys
        .map((k) => Expense.fromMap(
              jsonDecode(_box.get(k)!) as Map<String, dynamic>,
              id: k as int,
            ))
        .toList();
    list.sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  Future<void> addAll(List<Expense> items) async {
    for (final e in items) {
      await _box.add(jsonEncode(e.toMap()));
    }
  }

  Future<void> delete(int id) => _box.delete(id);
}