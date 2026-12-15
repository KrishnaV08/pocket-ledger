import 'expense.dart';

class Draft {
  const Draft({
    required this.id,
    required this.amount,
    required this.category,
    required this.description,
    required this.date,
  });

  final int id; // only for the UI, not the database id
  final double amount;
  final String category;
  final String description;
  final DateTime date;

  bool get valid => amount > 0;

  Draft copyWith({
    double? amount,
    String? category,
    String? description,
    DateTime? date,
  }) =>
      Draft(
        id: id,
        amount: amount ?? this.amount,
        category: category ?? this.category,
        description: description ?? this.description,
        date: date ?? this.date,
      );

  Expense toExpense() {
    final d = description.trim();
    return Expense(
      amount: amount,
      category: category,
      description: d.isEmpty ? 'Expense' : d,
      date: date,
    );
  }
}