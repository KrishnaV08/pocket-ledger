import 'package:flutter/foundation.dart';
import 'package:flutter_edge_ai/flutter_edge_ai.dart';

import 'expense.dart';
import 'expense_parser.dart';
import 'input_rules.dart';

final _format = ResponseFormat.jsonSchema({
  'type': 'object',
  'properties': {
    'expenses': {
      'type': 'array',
      'minItems': 1,
      'maxItems': 1,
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
});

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

const _receiptSystemPrompt = '''
You extract ONE total expense from raw OCR text of a single Indian receipt or bill.
Output only JSON.

Rules:
- amount: Use ONLY the final Grand Total / Net Payable / Total Paid. Ignore subtotals, CGST/SGST, item prices, quantities, phone numbers, and invoice numbers.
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
  ExtractionResult(this.expenses, this.attempts, this.latencyMs);
  final List<Expense> expenses;
  final int attempts;
  final int latencyMs;
}

class ExpenseExtractor {
  ExpenseExtractor(this._model, {this.maxAttempts = 2});
  final InferenceModel _model;
  final int maxAttempts;

  Future<ExtractionResult> extract(String text) async {
    final refusal = _model.refusalFor(_format);
    if (refusal != null) throw refusal;

    final sw = Stopwatch()..start();

    // Receipt OCR path: keep newlines, skip clause splitting, extract 1 total
    if (text.trimLeft().startsWith('Receipt:')) {
      final rawReceipt = text.replaceFirst(RegExp(r'^\s*Receipt:\s*'), '');
      final cleanedReceipt = _normalizeReceipt(rawReceipt);
      if (cleanedReceipt.isEmpty) throw StateError('Nothing to extract');

      final (items, tries) = await _extractClause(
        cleanedReceipt,
        0,
        systemPrompt: _receiptSystemPrompt,
        sourceLabel: 'receipt',
      );
      return ExtractionResult(items, tries, sw.elapsedMilliseconds);
    }

    // Standard sentence / voice path
    final clean = normalizeInput(text);
    final clauses = splitClauses(clean);
    if (clauses.isEmpty) throw StateError('Nothing to extract');
    debugPrint('clauses: $clauses');

    // One date phrase in the whole sentence applies to every clause.
    // Several phrases: each clause uses its own. None: today.
    final whole = scanDates(clean).daysAgo;

    final all = <Expense>[];
    var attempts = 0;
    for (final clause in clauses) {
      final scan = scanDates(clause);
      final days = whole.length == 1
          ? whole.first
          : (scan.daysAgo.length == 1 ? scan.daysAgo.first : 0);
      final (items, tries) = await _extractClause(scan.stripped, days);
      all.addAll(items);
      attempts += tries;
    }
    return ExtractionResult(all, attempts, sw.elapsedMilliseconds);
  }

  /// Cleans commas in numbers and currency symbols while preserving line breaks.
  String _normalizeReceipt(String text) {
    return text
        .split('\n')
        .map((line) {
          var t = line.replaceAllMapped(RegExp(r'(\d),(?=\d)'), (m) => m[1]!);
          t = t.replaceAll(RegExp(r'₹|\bRs\.?|\bINR\b', caseSensitive: false), ' ');
          return t.replaceAll(RegExp(r'\s+'), ' ').trim();
        })
        .where((l) => l.isNotEmpty)
        .join('\n');
  }

  Future<(List<Expense>, int)> _extractClause(
    String clause,
    int days, {
    String systemPrompt = _systemPrompt,
    String? sourceLabel,
  }) async {
    Object? lastError;
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      final chat = await _model.openChat(
        responseFormat: _format,
        systemInstruction: systemPrompt,
      );
      try {
        await chat.addQueryChunk(Message.text(text: clause, isUser: true));
        final buf = StringBuffer();
        var chunks = 0;
        await for (final r in chat.generateChatResponseAsync()) {
          if (r is TextResponse) {
            buf.write(r.token);
            if (++chunks > 150) {
              throw const FormatException('runaway generation');
            }
          }
        }
        debugPrint('"${sourceLabel ?? clause}" attempt $attempt raw: $buf');
        final items = parseExpenses(
          buf.toString(),
          source: sourceLabel ?? clause,
          forcedDaysAgo: days,
        );
        return (items, attempt);
      } on FormatException catch (e) {
        lastError = e;
      } on TypeError catch (e) {
        lastError = e;
      } on NonConformingStructuredOutputException catch (e) {
        lastError = e;
      } on IncompleteStructuredOutputException catch (e) {
        lastError = e;
      } finally {
        await chat.close();
      }
    }
    throw StateError(
        'Failed on "${sourceLabel ?? clause}" after $maxAttempts attempts: $lastError');
  }
}
