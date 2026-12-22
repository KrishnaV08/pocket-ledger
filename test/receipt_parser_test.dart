import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_ledger/receipt_parser.dart';

void main() {
  final now = DateTime(2026, 12, 17);

  test('grand total beats subtotal and tax lines', () {
    final r = parseReceipt('''
SPICE GARDEN RESTAURANT
Tax Invoice
GSTIN 09ABCDE1234F1Z5
Date: 14/12/2026
Butter Naan 2   80.00
Paneer Tikka   260.00
Subtotal   340.00
CGST 2.5%   8.50
SGST 2.5%   8.50
Grand Total   357.00
Thank you
''', now: now);
    expect(r.amount, 357.0);
    expect(r.merchant, 'Spice Garden Restaurant');
    expect(r.category, 'food');
    expect(r.date, DateTime(2026, 12, 14));
  });

  test('amount on the line after "Total"', () {
    final r = parseReceipt('DMART\nTotal\n1,245.50', now: now);
    expect(r.amount, 1245.5);
    expect(r.category, 'groceries');
  });

  test('falls back to subtotal', () {
    final r = parseReceipt('Corner Cafe\nSubtotal 180.00', now: now);
    expect(r.amount, 180.0);
    expect(r.category, 'food');
  });

  test('handles Rs. and comma amounts', () {
    final r = parseReceipt('Sharma Traders\nTotal Amount Rs. 2,500.00', now: now);
    expect(r.amount, 2500.0);
    expect(r.category, 'other');
  });

  test('no total found gives null amount', () {
    final r = parseReceipt('Random Shop\nThank you visit again', now: now);
    expect(r.amount, isNull);
    expect(r.merchant, 'Random Shop');
  });

  test('parses 05-Dec-26 and rejects future dates', () {
    expect(parseReceipt('X Store\nDate 05-Dec-26\nTotal 100.00', now: now).date,
        DateTime(2026, 12, 5));
    expect(parseReceipt('X Store\nDate 25/12/2027\nTotal 100.00', now: now).date,
        DateTime(2026, 12, 17));
  });

  test('categorizes short receipts and item-only receipts', () {
    expect(
      parseReceipt('Bata Store\nRunning Shoes 1499.00\nTotal 1499.00', now: now)
          .category,
      'shopping',
    );
    expect(
      parseReceipt(
        'Tax Invoice\n1 Nos Paracetamol Tablets 65.00\nTotal 65.00',
        now: now,
      ).category,
      'health',
    );
    expect(
      parseReceipt(
        'Order #42\nMasala Dosa 120.00\nFilter Coffee 40.00\nTotal 160.00',
        now: now,
      ).category,
      'food',
    );
  });

  test('handles hyphenated merchants and ignores toll-free/address noise', () {
    expect(
      parseReceipt('D-Mart Ready\nMilk 60.00\nTotal 60.00', now: now).category,
      'groceries',
    );
    expect(
      parseReceipt(
        'Blue Tokai Coffee\nOpp. Metro Station, MG Road\nLatte 260.00\nToll Free 1800-123-456\nTotal 260.00',
        now: now,
      ).category,
      'food',
    );
  });
}