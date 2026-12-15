class Expense {
  Expense({
    required this.amount,
    required this.category,
    required this.description,
    required this.date,
    this.id,
  });

  final double amount;
  final String category;
  final String description;
  final DateTime date;
  final int? id; // Hive key, set once saved

  Map<String, dynamic> toMap() => {
        'amount': amount,
        'category': category,
        'description': description,
        'date': date.toIso8601String(),
      };

  factory Expense.fromMap(Map<String, dynamic> m, {int? id}) => Expense(
        amount: (m['amount'] as num).toDouble(),
        category: m['category'] as String,
        description: m['description'] as String,
        date: DateTime.parse(m['date'] as String),
        id: id,
      );

  @override
  String toString() =>
      '₹$amount | $category | $description | '
      '${date.toIso8601String().substring(0, 10)}';
}