import 'dart:convert';

import '../categories/subcategories.dart';
import 'shop_words.dart';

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
  'phone_internet',
  'education',
  'personal_care',
  'fitness',
  'home_care',
  'household_help',
  'vehicle',
  'kids',
  'pets',
  'gifts',
  'donations',
  'insurance',
  'loan_emi',
  'taxes_fees',
  'cash',
  'other',
};

/// The category keys for received money. A credit takes only these and a
/// debit never does.
const incomeCategoryKeys = {
  'salary',
  'refund',
  'interest',
  'cashback',
  'investment_returns',
  'from_people',
  'other_income',
};

/// One known brand or service.
final class Merchant {
  const Merchant({
    required this.id,
    required this.name,
    required this.category,
    this.subcategory,
    this.transfer,
    this.color,
    this.ambiguous = false,
    this.intermediary = false,
    this.parent,
  });

  final String id;
  final String name;
  final String category;

  /// The one thing of [category] the brand sells ([subcategoryKeys]), or null.
  final String? subcategory;

  /// `cardBill` for a credit-card bill payment, else null.
  final String? transfer;

  /// The brand's primary colour as opaque ARGB (`0xFFRRGGBB`), or null.
  final int? color;

  /// The name is also a common given name, surname or everyday word, so it
  /// matches only in strict forms (see [MerchantDirectory.match]).
  final bool ambiguous;

  /// The merchant pays others on the user's behalf (a wallet, app store,
  /// bill-pay or card-bill service), so its name says nothing about who was
  /// finally paid.
  final bool intermediary;

  /// The id of the merchant this one belongs to ("instamart" is Swiggy's).
  final String? parent;
}

/// Words that may follow an ambiguous brand name and still mean the brand.
const _businessWords = {
  'CABS',
  'CLUB',
  'PAY',
  'PAYMENTS',
  'MONEY',
  'RETAIL',
  'STORES',
  'STORE',
  'FASHIONS',
  'INDIA',
  'TECH',
  'TECHNOLOGIES',
  'SERVICES',
  'INSURANCE',
  'FINANCE',
  'PETROLEUM',
  'ENERGY',
  'GAS',
  'FUELS',
  'MOBILITY',
  'ONLINE',
  'ENTERPRISES',
};

/// What may follow an ambiguous brand's UPI hint, after separators or digits.
const _paymentSuffixes = {'pay', 'order', 'payments', 'merchant', 'rzp', 'pg'};

final _separatorsAndDigits = RegExp(r'[.\-_0-9]+');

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

/// A category guessed from words in an unknown shop's name, or null: the
/// library's strong words only.
String? keywordCategory(String cleaned, ShopWords words) =>
    words.strongCategory(cleaned);

/// The bundled list of Indian brands, matched by name alias or UPI handle.
final class MerchantDirectory {
  MerchantDirectory._(this._byAlias, this._byHint)
    : _byId = {
        for (final m in [..._byAlias.values, ..._byHint.values]) m.id: m,
      },
      _aliasesOf = {for (final e in _byAlias.entries) e.value.id: []} {
    for (final e in _byAlias.entries) {
      _aliasesOf[e.value.id]!.add(e.key);
    }
  }

  /// Throws [FormatException] on bad JSON, a missing or mistyped key, an
  /// unknown category, a subcategory of another category or an alias that two
  /// entries share.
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
      final subcategory = entry['subcategory'];
      if (subcategory != null &&
          !(subcategoryKeys[category]?.contains(subcategory) ?? false)) {
        throw FormatException('$category: unknown subcategory $subcategory');
      }
      final merchant = Merchant(
        id: _expect<String>(entry['id'], 'id'),
        name: _expect<String>(entry['name'], 'name'),
        category: category,
        subcategory: subcategory as String?,
        transfer: entry['transfer'] as String?,
        color: _parseColor(entry['color']),
        ambiguous: entry['ambiguous'] == true,
        intermediary: entry['intermediary'] == true,
        parent: entry['parent'] as String?,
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
    final directory = MerchantDirectory._(byAlias, byHint);
    directory._checkParents();
    return directory;
  }

  final Map<String, Merchant> _byAlias;
  final Map<String, Merchant> _byHint;
  final Map<String, Merchant> _byId;
  final Map<String, List<String>> _aliasesOf;

  /// Throws [FormatException] on a parent that is not in the directory or a
  /// parent chain that loops.
  void _checkParents() {
    for (final m in _byId.values) {
      final seen = {m.id};
      for (var p = m.parent; p != null; p = _byId[p]!.parent) {
        if (!_byId.containsKey(p)) {
          throw FormatException('${m.id}: unknown parent $p');
        }
        if (!seen.add(p)) throw FormatException('${m.id}: parent loop');
      }
    }
  }

  /// The id of the top of [merchant]'s family: itself when it has no parent.
  String rootId(Merchant merchant) {
    var m = merchant;
    while (m.parent != null) {
      m = _byId[m.parent]!;
    }
    return m.id;
  }

  /// The merchant with this directory id, or null.
  Merchant? byId(String id) => _byId[id];

  /// Whether the payee name [counterparty] holds [merchant]'s name or one of
  /// its aliases as whole words ("Swiggy Instamart" holds SWIGGY).
  bool mentions(String? counterparty, Merchant merchant) {
    if (counterparty == null) return false;
    final name = ' ${_tidy(counterparty)} ';
    return [merchant.name, ...?_aliasesOf[merchant.id]].any((alias) {
      final tidy = _tidy(alias);
      return tidy.isNotEmpty && name.contains(' $tidy ');
    });
  }

  /// The merchant for a payee. A person must never read as a merchant, so
  /// both checks are strict.
  ///
  /// The UPI handle is checked first, only at the start of its local part
  /// (before `@`): the hint equals it, or is followed by `.`, `-`, `_` or a
  /// digit, or is 6+ letters long. An ambiguous brand needs the exact hint, or
  /// a separator or digit then a payment suffix (`swiggy.order`, `jio.pay`).
  ///
  /// Then the longest alias that starts the name (whole words only). An
  /// ambiguous brand needs the exact name or only business words after it
  /// (`OLA CABS`, never `OLA SHARMA`).
  Merchant? match({String? counterparty, String? upiId}) {
    if (upiId != null) {
      final local = upiId.split('@').first.toLowerCase();
      final byHint = _longest(_byHint, (hint) => _hintFits(hint, local));
      if (byHint != null) return byHint;
    }
    if (counterparty == null) return null;
    final names = {_tidy(counterparty), cleanPayee(counterparty)};
    String? best;
    for (final name in names) {
      // An alias fits only as the whole name or its leading whole words, so
      // look up each word prefix instead of scanning every alias.
      var end = name.length;
      while (true) {
        final alias = name.substring(0, end);
        if ((best == null || alias.length > best.length) &&
            _byAlias.containsKey(alias) &&
            _nameFits(alias, name)) {
          best = alias;
          break;
        }
        if (end == 0) break;
        final space = name.lastIndexOf(' ', end - 1);
        if (space < 0) break;
        end = space;
      }
    }
    return best == null ? null : _byAlias[best];
  }

  bool _hintFits(String hint, String local) {
    if (!local.startsWith(hint)) return false;
    final rest = local.substring(hint.length);
    if (rest.isEmpty) return true;
    final ambiguous = _byHint[hint]!.ambiguous;
    final gap = RegExp(r'^[.\-_0-9]').hasMatch(rest);
    if (!ambiguous) return gap || hint.length >= 6;
    return gap &&
        rest
            .split(_separatorsAndDigits)
            .where((t) => t.isNotEmpty)
            .every(_paymentSuffixes.contains);
  }

  bool _nameFits(String alias, String name) {
    if (name == alias) return true;
    if (!name.startsWith('$alias ')) return false;
    if (!_byAlias[alias]!.ambiguous) return true;
    return name
        .substring(alias.length + 1)
        .split(' ')
        .every(_businessWords.contains);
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

final _hexColor = RegExp(r'^#[0-9A-Fa-f]{6}$');

int? _parseColor(Object? value) {
  if (value == null) return null;
  if (value is! String || !_hexColor.hasMatch(value)) {
    throw FormatException('color: expected #RRGGBB');
  }
  return 0xFF000000 | int.parse(value.substring(1), radix: 16);
}
