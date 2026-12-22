import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_ledger/input_rules.dart';

void main() {
  group('normalizeInput', () {
    test('removes commas inside numbers', () {
      expect(normalizeInput('paid 2,500 rent'), 'paid 2500 rent');
    });
    test('expands k and lakh', () {
      expect(normalizeInput('got 2.5k for cab'), 'got 2500 for cab');
      expect(normalizeInput('1.5 lakh car emi'), '150000 car emi');
    });
    test('strips currency markers', () {
      expect(normalizeInput('paid ₹450 for milk'), 'paid 450 for milk');
    });
  });

  group('splitClauses', () {
    test('splits on and', () {
      expect(
        splitClauses('450 for groceries and 200 for cab yesterday'),
        ['450 for groceries', '200 for cab yesterday'],
      );
    });
    test('keeps a fragment without a number attached to its neighbor', () {
      expect(splitClauses('tea and biscuits for 50'), ['tea biscuits for 50']);
    });
  });

  group('scanDates', () {
    test('finds several phrases', () {
      expect(
        scanDates('lunch 180 today and dinner 320 two days ago').daysAgo,
        {0, 2},
      );
    });
    test('day before yesterday is 2, not 1', () {
      expect(scanDates('cab 90 day before yesterday').daysAgo, {2});
    });
    test('no date phrase', () {
      expect(scanDates('paid 2500 rent').daysAgo, isEmpty);
    });
  });

  group('keywordCategory', () {
    test('known keywords', () {
      expect(keywordCategory('rent'), 'bills');
      expect(keywordCategory('netflix'), 'bills');
      expect(keywordCategory('cab'), 'transport');
      expect(keywordCategory('chai and snacks'), 'food');
      expect(keywordCategory('medicines'), 'health');
      expect(keywordCategory('movies'), 'entertainment');
      expect(keywordCategory('shirts'), 'shopping');
      expect(keywordCategory('fruits'), 'groceries');
    });
    test('unknown returns null', () {
      expect(keywordCategory('gift for friend'), isNull);
    });
  });
}