import '../expense.dart';

List<Expense> sampleExpenses(DateTime now) {
  const rows = <(double, String, String, int)>[
    (450, 'groceries', 'groceries', 1),
    (200, 'transport', 'cab', 1),
    (649, 'bills', 'netflix', 3),
    (1200, 'shopping', 'shirt', 4),
    (350, 'bills', 'electricity bill', 5),
    (180, 'food', 'lunch', 0),
    (320, 'food', 'dinner', 2),
    (500, 'transport', 'petrol', 6),
    (230, 'health', 'medicine', 7),
    (600, 'entertainment', 'movie tickets', 8),
    (2500, 'bills', 'rent', 9),
    (420, 'food', 'zomato', 10),
    (220, 'groceries', 'vegetables', 12),
    (90, 'transport', 'auto', 13),
    (380, 'food', 'swiggy', 14),
    // last month
    (2500, 'bills', 'rent', 34),
    (1800, 'groceries', 'groceries', 36),
    (950, 'food', 'dinner out', 38),
    (640, 'transport', 'cab rides', 40),
    (1200, 'shopping', 'shoes', 41),
    (300, 'health', 'pharmacy', 43),
    (450, 'entertainment', 'concert', 44),
  ];
  return [
    for (final r in rows)
      Expense(
        amount: r.$1,
        category: r.$2,
        description: r.$3,
        date: DateTime(now.year, now.month, now.day - r.$4),
      ),
  ];
}