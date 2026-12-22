/// Cleans the text before the model sees it.
String normalizeInput(String text) {
  var t = text.toLowerCase();
  // 2,500 and 1,00,000 -> 2500 and 100000
  t = t.replaceAllMapped(RegExp(r'(\d),(?=\d)'), (m) => m[1]!);
  // 2.5k -> 2500
  t = t.replaceAllMapped(RegExp(r'(\d+(?:\.\d+)?)\s*k\b'),
      (m) => _num(double.parse(m[1]!) * 1000));
  // 1.5 lakh -> 150000
  t = t.replaceAllMapped(RegExp(r'(\d+(?:\.\d+)?)\s*(?:lakh|lac)s?\b'),
      (m) => _num(double.parse(m[1]!) * 100000));
  // drop currency markers
  t = t.replaceAll(RegExp(r'₹|\brs\.?|\binr\b|\brupees?\b'), ' ');
    return t.replaceAll(RegExp(r'\s+'), ' ').trim();
}

String _num(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toString();

const _words = {
  'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5,
  'six': 6, 'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10,
};

/// Returns days-ago if the text contains exactly ONE distinct date phrase.
/// Returns null if there are none or several, so the model's answer is used.
int? detectDaysAgo(String normalized) {
  var t = normalized;
  final found = <int>{};

  void take(RegExp re, int Function(RegExpMatch m) value) {
    for (final m in re.allMatches(t)) {
      found.add(value(m));
    }
    t = t.replaceAll(re, ' '); // so "yesterday" can't match inside a longer phrase
  }

  take(RegExp(r'day before yesterday'), (_) => 2);
  take(RegExp(r'\byesterday\b'), (_) => 1);
  take(
    RegExp(r'\b(\d+|one|two|three|four|five|six|seven|eight|nine|ten) days? ago\b'),
    (m) => int.tryParse(m[1]!) ?? _words[m[1]!]!,
  );
  take(RegExp(r'\b(today|tonight|this morning|this evening)\b'), (_) => 0);

  return found.length == 1 ? found.first : null;
}

const _keywords = <String, List<String>>{
  'bills': [
    'rent', 'electricity', 'water bill', 'phone bill', 'gas bill',
    'internet bill', 'recharge', 'broadband', 'postpaid', 'prepaid',
    'internet', 'wifi', 'netflix', 'spotify', 'subscription', 'emi',
    'insurance', 'cylinder', 'lpg',
  ],
  'transport': [
    'cab', 'cabs', 'uber', 'ola', 'rapido', 'auto', 'rickshaw', 'bus',
    'metro', 'train', 'flight', 'petrol', 'diesel', 'fuel', 'cng', 'parking',
    'toll', 'fastag',
  ],
  'groceries': [
    'grocery', 'groceries', 'vegetable', 'vegetables', 'veggies', 'milk',
    'bread', 'eggs', 'curd', 'fruit', 'fruits', 'kirana', 'supermarket',
    'dmart', 'd-mart', 'blinkit', 'zepto', 'bigbasket',
  ],
  'health': [
    'medicine', 'medicines', 'tablet', 'tablets', 'doctor', 'pharmacy',
    'chemist', 'clinic', 'hospital', 'medical', 'dental',
  ],
  'food': [
    'lunch', 'dinner', 'breakfast', 'restaurant', 'cafe', 'coffee', 'tea',
    'chai', 'pizza', 'burger', 'burgers', 'biryani', 'dosa', 'noodles',
    'zomato', 'swiggy', 'snack', 'snacks', 'bakery', 'sweets',
  ],
  'shopping': [
    'shirt', 'shirts', 't-shirt', 'tshirt', 'shoe', 'shoes', 'sneakers',
    'clothes', 'clothing', 'jeans', 'kurta', 'saree', 'dress', 'amazon',
    'flipkart', 'myntra', 'zudio',
  ],
  'entertainment': [
    'movie', 'movies', 'cinema', 'pvr', 'inox', 'theatre', 'theater',
    'concert', 'concerts', 'game', 'games',
  ],
};

/// Returns a category if the description clearly matches a keyword.
String? keywordCategory(String description) {
  final d = description.toLowerCase();
  for (final entry in _keywords.entries) {
    for (final k in entry.value) {
      if (RegExp('\\b${RegExp.escape(k)}\\b').hasMatch(d)) return entry.key;
    }
  }
  return null;
}

/// Date phrases found in the text, plus the text with them removed.
class DateScan {
  DateScan(this.daysAgo, this.stripped);
  final Set<int> daysAgo;
  final String stripped;
}

DateScan scanDates(String text) {
  var t = text;
  final found = <int>{};

  void take(RegExp re, int Function(RegExpMatch m) value) {
    for (final m in re.allMatches(t)) {
      found.add(value(m));
    }
    t = t.replaceAll(re, ' ');
  }

  take(RegExp(r'day before yesterday'), (_) => 2);
  take(RegExp(r'\byesterday\b'), (_) => 1);
  take(
    RegExp(r'\b(\d+|one|two|three|four|five|six|seven|eight|nine|ten) days? ago\b'),
    (m) => int.tryParse(m[1]!) ?? _words[m[1]!]!,
  );
  take(RegExp(r'\b(today|tonight|this morning|this evening)\b'), (_) => 0);

  return DateScan(found, t.replaceAll(RegExp(r'\s+'), ' ').trim());
}

/// Splits "A 450 and B 200 yesterday" into one clause per expense.
List<String> splitClauses(String normalized) {
  final hasDigit = RegExp(r'\d');
  final parts = normalized
      .split(RegExp(r'\s*(?:,|;|&|\.(?!\d)|\band\b|\bthen\b|\balso\b)\s*'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty);

  final clauses = <String>[];
  for (final p in parts) {
    final merge = clauses.isNotEmpty &&
        (!hasDigit.hasMatch(p) || !hasDigit.hasMatch(clauses.last));
    if (merge) {
      clauses[clauses.length - 1] = '${clauses.last} $p';
    } else {
      clauses.add(p);
    }
  }
  return clauses;
}

/// "450 for groceries" -> "groceries"
String cleanDescription(String d) {
  final cleaned = d
      .replaceAll(RegExp(r'\d+(?:\.\d+)?'), ' ')
      .replaceAll(RegExp(r'\b(?:spent|paid|bought|for|on|a|an|the|of)\b'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return cleaned.isEmpty ? d.trim() : cleaned;
}