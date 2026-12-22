import 'input_rules.dart' show keywordCategory;

class ParsedReceipt {
  const ParsedReceipt({
    required this.amount,
    required this.merchant,
    required this.date,
    required this.category,
  });
  final double? amount; // null = couldn't find a total, user types it
  final String merchant;
  final DateTime date;
  final String category;
}

const _tier1 = [
  'grand total',
  'total amount',
  'amount payable',
  'net payable',
  'net amount',
  'total payable',
  'amount due',
  'balance due',
  'bill amount',
  'bill total',
  'to pay',
];
const _skipLoose = [
  'saving',
  'discount',
  'qty',
  'quantity',
  'item',
  'tender',
  'change',
];
const _skipStrict = [
  'saving',
  'discount',
  'qty',
  'quantity',
  'item',
  'tender',
  'change',
  'cash',
  'round',
  'tax',
  'gst',
  'cgst',
  'sgst',
  'igst',
  'vat',
];

final _numRe = RegExp(r'\d+(?:\.\d{1,2})?');
final _onlyAmount = RegExp(
  r'^\s*(?:₹|rs\.?|inr)?\s*\d[\d,]*(?:\.\d{1,2})?\s*(?:/-)?\s*$',
  caseSensitive: false,
);
final _notMerchant = RegExp(
  r'\b(invoice|receipt|bill|gst|gstin|tax|cash memo|welcome|phone|tel|mob|order|date|time|customer|copy)\b',
);

String _stripCommas(String s) =>
    s.replaceAllMapped(RegExp(r'(\d),(?=\d)'), (m) => m[1]!);

double? _lastAmount(String line) {
  final ms = _numRe.allMatches(_stripCommas(line)).toList();
  return ms.isEmpty ? null : double.tryParse(ms.last[0]!);
}

/// Last matching line wins (totals are at the bottom). OCR often puts the
/// amount on the next line, so that is checked too.
double? _pick(List<String> lines, bool Function(String lower) match) {
  double? found;
  for (var i = 0; i < lines.length; i++) {
    if (!match(lines[i].toLowerCase())) continue;
    var a = _lastAmount(lines[i]);
    if (a == null &&
        i + 1 < lines.length &&
        _onlyAmount.hasMatch(lines[i + 1])) {
      a = _lastAmount(lines[i + 1]);
    }
    if (a != null && a > 0) found = a;
  }
  return found;
}

double? _largestDecimal(List<String> lines) {
  double? best;
  for (final l in lines) {
    for (final m in RegExp(r'\d+\.\d{2}').allMatches(_stripCommas(l))) {
      final v = double.parse(m[0]!);
      if (v < 1000000 && (best == null || v > best)) best = v;
    }
  }
  return best;
}

String _titleCase(String s) => s
    .toLowerCase()
    .split(RegExp(r'\s+'))
    .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
    .join(' ');

String? _merchant(List<String> lines) {
  for (final raw in lines.take(6)) {
    final l = raw.trim();
    if (_addressLike.hasMatch(l)) break; // the name comes before the address
    final letters = RegExp(r'[A-Za-z]').allMatches(l).length;
    if (letters < 3 || letters < l.length * 0.5) continue;
    if (_notMerchant.hasMatch(l.toLowerCase())) continue;
    return _titleCase(l.length > 40 ? l.substring(0, 40) : l);
  }
  return null;
}

const _months = {
  'jan': 1,
  'feb': 2,
  'mar': 3,
  'apr': 4,
  'may': 5,
  'jun': 6,
  'jul': 7,
  'aug': 8,
  'sep': 9,
  'oct': 10,
  'nov': 11,
  'dec': 12,
};

/// Day-first (Indian) formats. Rejects future dates and anything >2 years old.
DateTime? _findDate(String text, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  DateTime? build(int d, int m, int y) {
    if (y < 100) y += 2000;
    if (m < 1 || m > 12 || d < 1 || d > 31) return null;
    final dt = DateTime(y, m, d);
    if (dt.month != m) return null; // e.g. 31 Feb rolled over
    final tooNew = dt.isAfter(today.add(const Duration(days: 1)));
    final tooOld = dt.isBefore(
      DateTime(today.year - 2, today.month, today.day),
    );
    return (tooNew || tooOld) ? null : dt;
  }

  for (final m in RegExp(
    r'\b(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{4}|\d{2})\b',
  ).allMatches(text)) {
    final d = build(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
    if (d != null) return d;
  }
  for (
    final m = RegExp(
      r'\b(\d{1,2})[\s\-./]*(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*[\s\-.,/]*(\d{4}|\d{2})\b',
      caseSensitive: false,
    ).allMatches(text);
    ;
  ) {
    break;
  }
  for (final m in RegExp(
    r'\b(\d{1,2})[\s\-./]*(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*[\s\-.,/]*(\d{4}|\d{2})\b',
    caseSensitive: false,
  ).allMatches(text)) {
    final d = build(
      int.parse(m[1]!),
      _months[m[2]!.toLowerCase()]!,
      int.parse(m[3]!),
    );
    if (d != null) return d;
  }
  return null;
}

const _receiptKeywords = <String, List<String>>{
  'food': [
    'restaurant', 'restaurants', 'cafe', 'cafes', 'coffee', 'latte',
    'cappuccino', 'espresso', 'tea', 'chai', 'kitchen', 'bakery', 'bakers',
    'confectionery', 'dhaba', 'biryani', 'pizza', 'pizzas', 'burger', 'burgers',
    'sandwich', 'sandwiches', 'pasta', 'noodles', 'momos', 'dosa', 'idli',
    'thali', 'paratha', 'roti', 'naan', 'paneer', 'shawarma', 'swiggy',
    'zomato', 'hotel', 'canteen', 'sweets', 'mithai', 'juice', 'shakes',
    'ice cream', 'gelato', 'dessert', 'cake', 'pastry', 'dominos', 'mcdonalds',
    'kfc', 'starbucks', 'subway', 'haldiram', 'haldirams', 'bikanervala',
    'lunch', 'dinner', 'breakfast', 'snack', 'snacks', 'dining', 'eatery',
    'bistro', 'tiffin', 'catering', 'beverage', 'beverages',
  ],
  'groceries': [
    'dmart', 'd-mart', 'd mart', 'mart', 'supermarket', 'supermart',
    'hypermarket', 'bazaar', 'kirana', 'grocery', 'groceries', 'bigbasket',
    'big basket', 'blinkit', 'zepto', 'instamart', 'jiomart', 'reliance smart',
    'reliance fresh', 'spencers', 'nature basket', 'provision', 'provisions',
    'vegetable', 'vegetables', 'veggies', 'fruits', 'fruit', 'milk', 'dairy',
    'curd', 'bread', 'eggs', 'atta', 'rice', 'dal', 'sugar', 'flour',
    'cooking oil', 'detergent', 'toothpaste',
  ],
  'health': [
    'pharmacy', 'pharmacies', 'pharma', 'chemist', 'chemists', 'medical',
    'medicals', 'medplus', 'med plus', 'apollo', 'pharmeasy', 'netmeds',
    '1mg', 'clinic', 'clinics', 'hospital', 'hospitals', 'diagnostics',
    'diagnostic', 'pathology', 'lab', 'labs', 'medicine', 'medicines',
    'tablet', 'tablets', 'capsule', 'capsules', 'syrup', 'ointment', 'doctor',
    'dental', 'dentist', 'opticals', 'optical', 'healthcare', 'wellness',
    'ayurveda', 'ayurvedic',
  ],
  'transport': [
    'petrol', 'fuel', 'diesel', 'cng', 'pump', 'filling station',
    'indian oil', 'indianoil', 'iocl', 'bharat petroleum', 'bpcl',
    'hindustan petroleum', 'hpcl', 'nayara', 'shell', 'uber', 'ola', 'rapido',
    'cab', 'taxi', 'auto', 'rickshaw', 'parking', 'fastag', 'toll',
    'toll plaza', 'irctc', 'railway', 'railways', 'metro', 'metro rail',
    'bus', 'airline', 'airlines', 'flight', 'indigo', 'air india', 'spicejet',
    'vistara', 'akasa', 'redbus',
  ],
  'shopping': [
    'mall', 'fashion', 'lifestyle', 'electronics', 'garment', 'garments',
    'footwear', 'clothing', 'apparel', 'apparels', 'menswear', 'womenswear',
    'kidswear', 'textile', 'textiles', 'boutique', 'shirt', 'shirts',
    't-shirt', 'tshirt', 'tshirts', 'jeans', 'trousers', 'kurta', 'saree',
    'dress', 'jacket', 'shoe', 'shoes', 'sneakers', 'sandals', 'slippers',
    'bag', 'bags', 'backpack', 'watch', 'watches', 'headphones', 'earphones',
    'charger', 'laptop', 'croma', 'reliance digital', 'vijay sales', 'zudio',
    'westside', 'pantaloons', 'max fashion', 'decathlon', 'bata', 'nike',
    'adidas', 'puma', 'myntra', 'ajio', 'nykaa', 'amazon', 'flipkart',
    'meesho', 'ikea', 'hardware', 'stationery',
  ],
  'bills': [
    'electricity', 'electricity bill', 'water bill', 'gas bill', 'phone bill',
    'internet bill', 'recharge', 'broadband', 'postpaid', 'prepaid', 'wifi',
    'fiber', 'fibernet', 'insurance', 'premium', 'policy', 'lpg', 'indane',
    'hp gas', 'bharat gas', 'bescom', 'mahavitaran', 'tata power',
    'adani electricity', 'airtel', 'jio', 'bsnl', 'kwh', 'meter reading',
    'rent', 'emi', 'subscription', 'netflix', 'spotify',
  ],
  'entertainment': [
    'cinema', 'cinemas', 'pvr', 'inox', 'cinepolis', 'multiplex', 'movie',
    'movies', 'theatre', 'theater', 'imax', 'showtime', 'bookmyshow',
    'concert', 'concerts', 'amusement', 'wonderla', 'bowling', 'arcade',
    'gaming', 'museum',
  ],
};

bool _hasWord(String text, String k) {
  // Ignore "Toll Free" customer-care lines when matching road tolls.
  if (k == 'toll') {
    return RegExp(r'\btoll\b(?!\s*[-]?\s*free)').hasMatch(text);
  }
  return RegExp('\\b${RegExp.escape(k)}\\b').hasMatch(text);
}

String _category(String merchant, String receiptText) {
  final m = merchant.toLowerCase();
  for (final e in _receiptKeywords.entries) {
    if (e.value.any((k) => _hasWord(m, k))) return e.key;
  }
  final mRule = keywordCategory(merchant);
  if (mRule != null) return mRule;

  final t = receiptText.toLowerCase();
  String? best;
  var bestHits = 0;
  for (final e in _receiptKeywords.entries) {
    final hits = e.value.where((k) => _hasWord(t, k)).length;
    if (hits > bestHits) {
      best = e.key;
      bestHits = hits;
    }
  }
  return best ?? keywordCategory(receiptText) ?? 'other';
}

final _addressLike = RegExp(
  r'\b(shed|plot|flat|floor|road|rd|street|nagar|marg|opp|opposite|near|behind|'
  r'sector|phase|colony|complex|chowk|lane|building|bldg|maharashtra|mumbai|'
  r'delhi|bengaluru|bangalore|chennai|kolkata|hyderabad|pune|noida|gurgaon|'
  r'gurugram|lucknow|karnataka|gujarat|rajasthan|punjab|haryana|kerala|'
  r'telangana|uttar pradesh|tamil nadu|india|ph|phone|tel|mob|mobile|pin|'
  r'pincode)\b|\b\d{6}\b|\bno\.\s*\d',
  caseSensitive: false,
);

final _headerEnd = RegExp(
  r'\b(date|time|receipt\s*#|invoice|bill\s*no|order\s*no)\b',
  caseSensitive: false,
);
final _totalsStart = RegExp(
  r'sub\s*-?\s*total|\btotal\b|cgst|sgst|igst|\bgst\b|\btax\b|amount payable|net payable',
  caseSensitive: false,
);
final _columnHeader = RegExp(
  r'\b(article|description|hsn|qty|quantity|item|rate|price|particulars|amount|mrp|sl)\b',
  caseSensitive: false,
);
final _metaLine = RegExp(
  r'\b(date|time|receipt|invoice|store|cashier|assoc|bill|order|customer|phone)\b',
  caseSensitive: false,
);

/// Lines between the header block and the totals: the purchased items.
List<String> _itemLines(List<String> lines) {
  var start = lines.indexWhere(_headerEnd.hasMatch);
  start = start < 0 ? (lines.length < 5 ? lines.length : 5) : start + 1;
  final out = <String>[];
  for (final l in lines.skip(start)) {
    if (_totalsStart.hasMatch(l)) break;
    if (_columnHeader.hasMatch(l) || _metaLine.hasMatch(l)) continue;
    out.add(l);
  }
  return out;
}

/// "1 Nos RUNNING SHOES 64041900" -> "Running Shoes"
String? _firstItem(List<String> items) {
  for (final raw in items) {
    if (RegExp(r'^\s*size\b', caseSensitive: false).hasMatch(raw)) continue;
    final l = raw
        .replaceAll(
          RegExp(r'^\s*\d+\s*(?:nos?\.?|pcs?|x|qty)?\s+', caseSensitive: false),
          '',
        )
        .replaceAll(RegExp(r'[\d,.\s]+$'), '')
        .trim();
    if (RegExp(r'[A-Za-z]').allMatches(l).length >= 4) return _titleCase(l);
  }
  return null;
}

ParsedReceipt parseReceipt(String ocr, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final lines = ocr
      .split(RegExp(r'[\r\n]+'))
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();

  bool isSub(String l) => RegExp(r'sub\s*-?\s*total').hasMatch(l);
  bool hasAny(String l, List<String> words) => words.any(l.contains);

  final amount =
      _pick(lines, (l) => _tier1.any(l.contains) && !hasAny(l, _skipLoose)) ??
      _pick(
        lines,
        (l) =>
            RegExp(r'\btotal\b').hasMatch(l) &&
            !isSub(l) &&
            !hasAny(l, _skipStrict),
      ) ??
      _pick(lines, isSub) ??
      _largestDecimal(lines);

  final merchant = _merchant(lines);
  final items = _itemLines(lines);
  final resolvedMerchant = merchant ?? _firstItem(items) ?? 'Receipt';
  // Scan all non-address lines (not just _itemLines) so short receipts and
  // header/label lines still contribute category clues without address noise.
  final categoryLines = lines.where((l) => !_addressLike.hasMatch(l)).join('\n');
  return ParsedReceipt(
    amount: amount,
    // Logo-only receipts have no readable name, so use the first item.
    merchant: resolvedMerchant,
    date: _findDate(ocr, n) ?? DateTime(n.year, n.month, n.day),
    category: _category(merchant ?? resolvedMerchant, categoryLines),
  );
}
