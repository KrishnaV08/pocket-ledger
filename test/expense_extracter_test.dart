import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_ledger/expense_extractor.dart';
import 'package:pocket_ledger/llm/llm_backend.dart';

import 'fakes/fake_llm_backend.dart';


String _one(num amount, String category, String desc, [int ago = 0]) =>
    '{"expenses":[{"amount":$amount,"category":"$category",'
    '"description":"$desc","days_ago":$ago}]}';

DateTime _daysAgo(int n) {
  final d = DateTime.now();
  return DateTime(d.year, d.month, d.day - n);
}

void main() {
  test('on-device style: one call per clause, date applied from code', () async {
    final backend = FakeLlmBackend([
      _one(450, 'groceries', 'groceries'),
      _one(200, 'transport', 'cab'),
    ]);
    final r = await ExpenseExtractor(backend)
        .extract('450 groceries and 200 cab yesterday');

    expect(backend.calls, ['450 groceries', '200 cab']);
    expect(r.expenses.map((e) => e.amount), [450, 200]);
    expect(r.expenses.every((e) => e.date == _daysAgo(1)), isTrue);
  });

  test('retries once when the amount is not in the input', () async {
    final backend = FakeLlmBackend([
      _one(64, 'bills', 'netflix'), // truncated, fails the grounding check
      _one(649, 'bills', 'netflix'),
    ]);
    final r = await ExpenseExtractor(backend).extract('netflix 649');

    expect(r.attempts, 2);
    expect(r.expenses.single.amount, 649);
  });

  test('gives up after maxAttempts', () async {
    final backend = FakeLlmBackend([
      _one(1, 'bills', 'x'),
      _one(2, 'bills', 'x'),
    ]);
    await expectLater(
      ExpenseExtractor(backend).extract('netflix 649'),
      throwsStateError,
    );
    expect(backend.calls.length, 2);
  });

  test('an invalid key is not retried', () async {
    final backend = FakeLlmBackend([
      const LlmException(LlmFailureKind.invalidKey, 'bad key'),
      _one(649, 'bills', 'netflix'),
    ]);
    await expectLater(
      ExpenseExtractor(backend).extract('netflix 649'),
      throwsA(isA<LlmException>()),
    );
    expect(backend.calls.length, 1);
  });

  test('a malformed answer from a cloud backend is retried', () async {
    final backend = FakeLlmBackend([
      const LlmException(LlmFailureKind.badResponse, 'not json'),
      _one(649, 'bills', 'netflix'),
    ], multi: true, onDevice: false);
    final r = await ExpenseExtractor(backend).extract('netflix 649');
    expect(r.attempts, 2);
  });

  test('multi-item backend: one call, and code overrides the model date', () async {
    final backend = FakeLlmBackend([
      '{"expenses":['
          '{"amount":450,"category":"groceries","description":"groceries","days_ago":0},'
          '{"amount":200,"category":"transport","description":"cab","days_ago":0}]}',
    ], multi: true, onDevice: false);
    final r = await ExpenseExtractor(backend)
        .extract('450 groceries and 200 cab yesterday');

    expect(backend.calls.length, 1);
    expect(r.expenses.length, 2);
    expect(r.expenses.every((e) => e.date == _daysAgo(1)), isTrue);
    expect(r.onDevice, isFalse);
  });

  test('receipt text is never sent to a cloud backend', () async {
    final backend = FakeLlmBackend([], multi: true, onDevice: false);
    await expectLater(
      ExpenseExtractor(backend).extract('Receipt:\nPUMA\nTotal 3899.90'),
      throwsA(isA<LlmException>()),
    );
    expect(backend.calls, isEmpty);
  });
    test('after retries a provider failure surfaces as LlmException', () async {
    final backend = FakeLlmBackend([
      const LlmException(LlmFailureKind.badResponse, 'first'),
      const LlmException(LlmFailureKind.badResponse, 'second'),
    ], multi: true, onDevice: false);
    await expectLater(
      ExpenseExtractor(backend).extract('netflix 649'),
      throwsA(isA<LlmException>()),
    );
    expect(backend.calls.length, 2);
  });
  
}