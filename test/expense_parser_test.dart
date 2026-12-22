import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_ledger/expense.dart';
import 'package:pocket_ledger/expense_parser.dart';

String _raw(num amount, String category, String desc, int daysAgo) =>
    '{"expenses":[{"amount":$amount,"category":"$category",'
    '"description":"$desc","days_ago":$daysAgo}]}';

void main() {
  final now = DateTime(2026, 12, 15);

  test('parses a valid expense and computes the date in code', () {
    final r = parseExpenses(_raw(649, 'bills', 'netflix', 3),
        source: '649 netflix', now: now);
    expect(r.single.amount, 649);
    expect(r.single.date, DateTime(2026, 12, 12));
  });

  test('forced days overrides the model', () {
    final r = parseExpenses(_raw(180, 'food', 'lunch', 0),
        source: '180 lunch', forcedDaysAgo: 2, now: now);
    expect(r.single.date, DateTime(2026, 12, 13));
  });

  test('rejects an amount that is not in the input', () {
    expect(
      () => parseExpenses(_raw(2, 'bills', 'rent', 0),
          source: '2500 rent', now: now),
      throwsFormatException,
    );
  });

  test('rejects an unknown category', () {
    expect(
      () => parseExpenses(_raw(50, 'pets', 'food', 0),
          source: '50 food', now: now),
      throwsFormatException,
    );
  });

  test('keyword rule corrects a wrong model category', () {
    final r = parseExpenses(_raw(2500, 'transport', 'rent', 0),
        source: '2500 rent', now: now);
    expect(r.single.category, 'bills');
  });

  test('keyword rule falls back to source input when description is generic', () {
    final r = parseExpenses(_raw(40, 'other', 'evening drink', 0),
        source: '40 chai', now: now);
    expect(r.single.category, 'food');
  });

  test('rules can be switched off', () {
    final r = parseExpenses(_raw(2500, 'transport', 'rent', 0),
        source: '2500 rent', useRules: false, now: now);
    expect(r.single.category, 'transport');
  });

  test('expense survives a map round trip', () {
    final e = Expense(
        amount: 99.5, category: 'food', description: 'tea', date: now);
    final back = Expense.fromMap(e.toMap());
    expect(back.amount, 99.5);
    expect(back.date, now);
  });
}