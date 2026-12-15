import 'expense.dart';

class MonthStats {
  MonthStats(this.total, this.count, this.categories);
  final double total;
  final int count;
  final List<MapEntry<String, double>> categories; // biggest first
}

MonthStats statsFor(List<Expense> items, DateTime month) {
  final map = <String, double>{};
  var total = 0.0;
  var count = 0;
  for (final e in items) {
    if (e.date.year == month.year && e.date.month == month.month) {
      map[e.category] = (map[e.category] ?? 0) + e.amount;
      total += e.amount;
      count++;
    }
  }
  final cats = map.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  return MonthStats(total, count, cats);
}

DateTime previousMonth(DateTime d) => DateTime(d.year, d.month - 1);