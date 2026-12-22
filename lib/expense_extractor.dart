import 'dart:developer';

import 'package:flutter/foundation.dart';

import 'expense.dart';
import 'expense_parser.dart';
import 'input_rules.dart';
import 'llm/llm_backend.dart';

/// [maxItems] is 1 for the on-device model (one clause per call) and larger
/// for backends that can handle a whole sentence in one call.
Map<String, dynamic> _schema(int maxItems) => {
  'type': 'object',
  'properties': {
    'expenses': {
      'type': 'array',
      'minItems': 1,
      'maxItems': maxItems,
      'items': {
        'type': 'object',
        'properties': {
          'amount': {'type': 'number', 'minimum': 0, 'maximum': 10000000},
          'category': {'type': 'string', 'enum': expenseCategories},
          'description': {'type': 'string', 'maxLength': 40},
          'days_ago': {'type': 'integer', 'minimum': 0, 'maximum': 365},
        },
        'required': ['amount', 'category', 'description', 'days_ago'],
        'additionalProperties': false,
      },
    },
  },
  'required': ['expenses'],
  'additionalProperties': false,
};

const _systemPrompt = '''
You extract expenses from the user's message. Amounts are in Indian rupees.
Output only JSON.

Rules:
- days_ago: 0 = today, 1 = yesterday, 2 = day before yesterday, "3 days ago" = 3. If no time is mentioned, use 0.
- groceries = supermarket, vegetables, kirana, milk, fruits.
- food = restaurants, cafes, snacks, takeaway, food delivery.
- transport = cab, auto, bus, metro, petrol, fuel, parking.
- bills = electricity, water, phone, internet, rent, subscriptions.
- shopping = clothes, electronics, household items.
- If nothing fits, use other.

The message contains exactly one expense.

Example input: paid 350 for electricity bill
Example output: {"expenses":[{"amount":350,"category":"bills","description":"electricity bill","days_ago":0}]}
''';

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// For backends that take the whole sentence at once. It gets today's date,
/// so phrases like "last Friday" can be resolved.
String _multiPrompt(DateTime now) {
  final iso =
      '${now.year}-${now.month.toString().padLeft(2, '0')}-'
      '${now.day.toString().padLeft(2, '0')}';
  return '''
You extract expenses from the user's message. Amounts are in Indian rupees.
Output only JSON.

Today is $iso (${_weekdays[now.weekday - 1]}).

Rules:
- Output one entry per expense, in the order they appear.
- amount: the exact number written for that expense. Never invent or add amounts.
- days_ago: days before today. 0 = today, 1 = yesterday, "3 days ago" = 3, "last Friday" = days since that Friday. If no time is mentioned, use 0. One date phrase can apply to several expenses.
- groceries = supermarket, vegetables, kirana, milk, fruits.
- food = restaurants, cafes, snacks, takeaway, food delivery.
- transport = cab, auto, bus, metro, petrol, fuel, parking.
- bills = electricity, water, phone, internet, rent, subscriptions.
- shopping = clothes, electronics, household items.
- health = pharmacy, doctor, medicine.
- entertainment = movies, games, events.
- If nothing fits, use other.

Example input: paid 350 for electricity bill and 90 for auto 2 days ago
Example output: {"expenses":[{"amount":350,"category":"bills","description":"electricity bill","days_ago":2},{"amount":90,"category":"transport","description":"auto","days_ago":2}]}
''';
}

const _receiptSystemPrompt = '''
You extract ONE total expense from raw OCR text of a single Indian receipt or bill.
Output only JSON.

Rules:
- amount: Use ONLY the final Grand Total / Net Payable / Total Paid.
  CRITICAL: Extract the exact amount as printed on the receipt. If the receipt has decimal places (e.g., 472.50 or 472.5), use 472.50 or 472.5. Do NOT round or truncate to an integer like 472. Preserve exact decimals.
  Ignore subtotals, CGST/SGST, individual item prices, quantities, phone numbers, and invoice numbers.
- description: Short, clean merchant or store name (usually at the top of the receipt).
- category: Pick the best fit:
  - groceries = supermarket, vegetables, kirana, milk, fruits.
  - food = restaurants, cafes, bakery, snacks, takeaway.
  - transport = cab, fuel, petrol, parking, toll.
  - bills = electricity, water, phone, internet, rent, subscriptions.
  - shopping = clothes, electronics, retail, household items.
  - health = pharmacy, medicine, hospital, clinic.
  - entertainment = movie, cinema, events.
  - If nothing fits, use other.
- days_ago: Always 0.

Example input:
BLUE TOKAI COFFEE
Latte 260.00
Croissant 190.00
Subtotal 450.00
CGST 2.5% 11.25
SGST 2.5% 11.25
Grand Total 472.50
Example output: {"expenses":[{"amount":472.5,"category":"food","description":"Blue Tokai Coffee","days_ago":0}]}
''';

class ExtractionResult {
  ExtractionResult(
    this.expenses,
    this.attempts,
    this.latencyMs, {
    this.onDevice = true,
  });
  final List<Expense> expenses;
  final int attempts;
  final int latencyMs;
  final bool onDevice;
}

class ExpenseExtractor {
  ExpenseExtractor(this._backend, {this.maxAttempts = 2});

  final LlmBackend _backend;
  final int maxAttempts;

  Future<ExtractionResult> extract(String text) async {
    final sw = Stopwatch()..start();

    // Receipt OCR path: keep newlines, skip clause splitting, extract 1 total.
    if (text.trimLeft().startsWith('Receipt:')) {
      // Receipts are read on this device only, whatever engine is selected.
      if (!_backend.isOnDevice) {
        throw const LlmException(
          LlmFailureKind.unsupported,
          'Receipts are only read on this device.',
        );
      }
      final rawReceipt = text.replaceFirst(RegExp(r'^\s*Receipt:\s*'), '');
      final cleanedReceipt = _normalizeReceipt(rawReceipt);
      if (cleanedReceipt.isEmpty) throw StateError('Nothing to extract');
if (kDebugMode) {
  debugPrint('CLEANED OCR (${cleanedReceipt.length} chars):\n$cleanedReceipt');
}

      final (items, tries) = await _run(
        cleanedReceipt,
        0,
        systemPrompt: _receiptSystemPrompt,
        maxItems: 1,
        label: 'receipt',
        snapReceipt: true,
      );
      return ExtractionResult(
        items,
        tries,
        sw.elapsedMilliseconds,
        onDevice: true,
      );
    }

    // Standard sentence / voice path
    final clean = normalizeInput(text);
    final clauses = splitClauses(clean);
    if (clauses.isEmpty) throw StateError('Nothing to extract');
    if (kDebugMode) debugPrint('clauses: $clauses');

    // One date phrase in the whole sentence applies to every clause.
    // Several phrases: each clause uses its own. None: today.
    final whole = scanDates(clean).daysAgo;

    // Capable backend: the whole sentence in one call. Code still overrides
    // the date when the sentence has exactly one date phrase.
    if (_backend.supportsMultiItem) {
      final (items, tries) = await _run(
        clean,
        whole.length == 1 ? whole.first : null,
        systemPrompt: _multiPrompt(DateTime.now()),
        maxItems: 10,
      );
      return ExtractionResult(
        items,
        tries,
        sw.elapsedMilliseconds,
        onDevice: _backend.isOnDevice,
      );
    }

    // Small on-device model: one clause per call.
    final all = <Expense>[];
    var attempts = 0;
    for (final clause in clauses) {
      final scan = scanDates(clause);
      final days = whole.length == 1
          ? whole.first
          : (scan.daysAgo.length == 1 ? scan.daysAgo.first : 0);
      final (items, tries) = await _run(
        scan.stripped,
        days,
        systemPrompt: _systemPrompt,
        maxItems: 1,
      );
      all.addAll(items);
      attempts += tries;
    }
    return ExtractionResult(
      all,
      attempts,
      sw.elapsedMilliseconds,
      onDevice: _backend.isOnDevice,
    );
  }

  /// Cleans commas in numbers and currency symbols while preserving line breaks.
  String _normalizeReceipt(String text) {
    return text
        .split('\n')
        .map((line) {
          var t = line.replaceAllMapped(RegExp(r'(\d),(?=\d)'), (m) => m[1]!);
          t = t.replaceAll(
            RegExp(r'₹|\bRs\.?|\bINR\b', caseSensitive: false),
            ' ',
          );
          return t.replaceAll(RegExp(r'\s+'), ' ').trim();
        })
        .where((l) => l.isNotEmpty)
        .join('\n');
  }

  Future<(List<Expense>, int)> _run(
    String input,
    int? days, {
    required String systemPrompt,
    required int maxItems,
    String? label,
    bool snapReceipt = false,
  }) async {
    final schema = _schema(maxItems);
    Object? lastError;
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        final raw = await _backend.completeJson(
          systemPrompt: systemPrompt,
          userMessage: input,
          jsonSchema: schema,
        );
        if (kDebugMode) {
          debugPrint('"${label ?? input}" attempt $attempt raw: $raw');
        }
        final json = snapReceipt ? _snapReceiptDecimal(raw, input) : raw;
        final items = parseExpenses(json, source: input, forcedDaysAgo: days);
        return (items, attempt);
      } on LlmException catch (e) {
        if (!e.retryable) rethrow; // bad key, rate limit, offline: don't retry
        lastError = e;
      } on FormatException catch (e) {
        lastError = e;
      } on TypeError catch (e) {
        lastError = e;
      }
    }
    if (lastError is LlmException) throw lastError;
    throw StateError(
      'Failed on "${label ?? input}" after $maxAttempts attempts: $lastError',
    );
  }

  /// If the model truncated a receipt total (e.g. 472 instead of 472.50),
  /// snap it back to the exact decimal found in the OCR text.
  String _snapReceiptDecimal(String json, String receiptText) {
    final amountMatch = RegExp(
      r'"amount"\s*:\s*(\d+)(?!\.\d)',
    ).firstMatch(json);
    if (amountMatch == null) return json;

    final intPart = amountMatch.group(1)!;
    // If the exact integer already exists as a standalone number, keep it
    if (RegExp('(?<!\\d)$intPart(?!\\.\\d|\\d)').hasMatch(receiptText)) {
      return json;
    }

    // Otherwise, look for the matching decimal (e.g. 472.50) in the receipt
    final decMatch = RegExp(
      '(?<!\\d)($intPart\\.\\d+)(?!\\d)',
    ).firstMatch(receiptText);
    if (decMatch == null) return json;

    return json.replaceRange(
      amountMatch.start,
      amountMatch.end,
      '"amount":${decMatch.group(1)!}',
    );
  }
}
