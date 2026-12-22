import 'dart:convert';

import 'expense.dart';
import 'input_rules.dart';

const expenseCategories = [
  'food', 'groceries', 'transport', 'shopping',
  'bills', 'entertainment', 'health', 'other',
];

/// Validates model output and converts days_ago into a real date.
/// Throws FormatException if anything is off, so the caller can retry.
List<Expense> parseExpenses(
  String raw, {
  required String source,
  int? forcedDaysAgo,
  bool useRules = true,
  DateTime? now,
}) {
  final base = now ?? DateTime.now();
  final sourceNumbers = RegExp(r'\d+(?:\.\d+)?')
      .allMatches(source)
      .map((m) => double.parse(m[0]!))
      .toSet();

  final json = jsonDecode(raw) as Map<String, dynamic>;
  final list = (json['expenses'] as List).cast<Map<String, dynamic>>();
  if (list.isEmpty) throw const FormatException('no expenses found');

  return list.map((e) {
    final amount = (e['amount'] as num).toDouble();
    if (amount <= 0) throw FormatException('amount must be > 0, got $amount');
    if (!sourceNumbers.contains(amount)) {
      throw FormatException('amount $amount does not appear in the input');
    }

    final description = cleanDescription(e['description'] as String);
    final modelCategory = e['category'] as String;
    if (!expenseCategories.contains(modelCategory)) {
      throw FormatException('unknown category: $modelCategory');
    }
    final category = useRules
        ? (keywordCategory(description) ??
              keywordCategory(source) ??
              modelCategory)
        : modelCategory;

    final daysAgo = forcedDaysAgo ?? (e['days_ago'] as num).toInt();
    final date = DateTime(base.year, base.month, base.day - daysAgo);

    return Expense(
      amount: amount,
      category: category,
      description: description,
      date: date,
    );
  }).toList();
}