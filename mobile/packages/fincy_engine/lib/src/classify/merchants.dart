import 'dart:convert';

/// The category keys used across the ledger.
const categoryKeys = {
  'food',
  'groceries',
  'transport',
  'fuel',
  'shopping',
  'rent',
  'utilities',
  'subscriptions',
  'entertainment',
  'travel',
  'personal_transfer',
  'health',
  'investments',
  'other',
};

/// One known brand or service.
final class Merchant {
  const Merchant({
    required this.id,
    required this.name,
    required this.category,
    this.transfer,
  });

  final String id;
  final String name;
  final String category;

  /// `cardBill` for a credit-card bill payment, else null.
  final String? transfer;
}

final _gatewayPrefix = RegExp(r'^[A-Z]{2,8}\*');
final _notLetters = RegExp(r'[^A-Z ]');
final _notLettersOrDigits = RegExp(r'[^A-Z0-9 ]');
final _spaces = RegExp(r'\s+');

const _suffixTokens = {
  'LTD',
  'LIMITED',
  'LIMIT',
  'LI',
  'PVT',
  'PRIVATE',
  'INDIA',
  'MARKETPLACE',
  'FOOD',
  'FOO',
  'FOOD2',
  'TECHNOLOGIES',
  'SERVICES',
};

/// A payee name without payment-gateway prefix, company suffixes, digits and
/// punctuation: `RAZ*SWIGGY` and `SWIGGY PVT LTD` both give `SWIGGY`.
String cleanPayee(String raw) {
  final name = raw.toUpperCase().trim().replaceFirst(_gatewayPrefix, '');
  final words = name
      .replaceAll(_notLetters, ' ')
      .split(_spaces)
      .where((w) => w.isNotEmpty)
      .toList();
  while (words.isNotEmpty && _suffixTokens.contains(words.last)) {
    words.removeLast();
  }
  return words.join(' ');
}

/// Upper case, punctuation to spaces, digits kept: how aliases are stored.
String _tidy(String raw) => raw
    .toUpperCase()
    .replaceAll(_notLettersOrDigits, ' ')
    .split(_spaces)
    .where((w) => w.isNotEmpty)
    .join(' ');

final _keywords = <(String, RegExp)>[
  ('health', RegExp(r'\b(MEDICAL|CHEMIST|PHARMA\w*)\b')),
  ('fuel', RegExp(r'\b(PETROL|FUELS?|FILLING)\b')),
  ('food', RegExp(r'\b(HOTEL|CAFE|DHABA|RESTAURANT|FOODS)\b')),
  ('groceries', RegExp(r'\b(KIRANA|VEGETABLES?|GENERAL STORE|MART)\b')),
];

/// A category guessed from words in an unknown shop's name, or null.
String? keywordCategory(String cleaned) {
  final name = cleaned.toUpperCase();
  for (final (category, pattern) in _keywords) {
    if (pattern.hasMatch(name)) return category;
  }
  return null;
}

/// The bundled list of Indian brands, matched by name alias or UPI handle.
final class MerchantDirectory {
  MerchantDirectory._(this._byAlias, this._byHint);

  /// Throws [FormatException] on bad JSON, a missing or mistyped key, an
  /// unknown category or an alias that two entries share.
  factory MerchantDirectory.fromJson(String json) {
    final root = _expect<Map<String, Object?>>(jsonDecode(json), 'directory');
    final byAlias = <String, Merchant>{};
    final byHint = <String, Merchant>{};
    for (final raw in _expect<List<Object?>>(root['merchants'], 'merchants')) {
      final entry = _expect<Map<String, Object?>>(raw, 'merchant');
      final category = _expect<String>(entry['category'], 'category');
      if (!categoryKeys.contains(category)) {
        throw FormatException('unknown category $category');
      }
      final merchant = Merchant(
        id: _expect<String>(entry['id'], 'id'),
        name: _expect<String>(entry['name'], 'name'),
        category: category,
        transfer: entry['transfer'] as String?,
      );
      for (final alias in _expect<List<Object?>>(entry['aliases'], 'aliases')) {
        final key = _tidy(_expect<String>(alias, 'alias'));
        if (byAlias.containsKey(key)) {
          throw FormatException('alias $key is shared');
        }
        byAlias[key] = merchant;
      }
      for (final hint in _expect<List<Object?>>(entry['upi'], 'upi')) {
        byHint[_expect<String>(hint, 'upi hint').toLowerCase()] = merchant;
      }
    }
    return MerchantDirectory._(byAlias, byHint);
  }

  final Map<String, Merchant> _byAlias;
  final Map<String, Merchant> _byHint;

  /// The merchant for a payee: the UPI handle is checked first, then the
  /// longest alias that starts the name (whole words only).
  Merchant? match({String? counterparty, String? upiId}) {
    if (upiId != null) {
      final handle = upiId.split('@').first.toLowerCase();
      final byHint = _longest(_byHint, (hint) => handle.contains(hint));
      if (byHint != null) return byHint;
    }
    if (counterparty == null) return null;
    final names = {_tidy(counterparty), cleanPayee(counterparty)};
    return _longest(
      _byAlias,
      (alias) => names.any((n) => n == alias || n.startsWith('$alias ')),
    );
  }

  static Merchant? _longest(
    Map<String, Merchant> index,
    bool Function(String key) fits,
  ) {
    String? best;
    for (final key in index.keys) {
      if (fits(key) && (best == null || key.length > best.length)) best = key;
    }
    return best == null ? null : index[best];
  }
}

T _expect<T>(Object? value, String what) {
  if (value is T) return value;
  throw FormatException('$what: expected $T');
}
