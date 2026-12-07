import 'dart:convert';

import 'package:meta/meta.dart';

import '../domain/transaction.dart';
import 'banks.dart';

/// The parser's data: classifier patterns and bank templates.
/// Loaded once; a bad bundle fails here, never while parsing a message.
final class ParserBundle {
  ParserBundle._({
    required this.version,
    required this.currency,
    required this.bankSender,
    required this.otp,
    required this.transactionVerb,
    required this.loanAd,
    required this.promo,
    required this.reminder,
    required this.balanceOnly,
    required this.banks,
    required this.templates,
  });

  /// Throws [FormatException] on bad JSON, a missing or mistyped key, or an
  /// invalid regex.
  static ParserBundle fromJson(String json) {
    final root = _expect<Map<String, Object?>>(jsonDecode(json), 'bundle');
    final classifier = _expect<Map<String, Object?>>(
      root['classifier'],
      'classifier',
    );
    final gate = _expect<Map<String, Object?>>(root['gate'], 'gate');
    return ParserBundle._(
      currency: _regex(gate, 'currency'),
      version: _expect<int>(root['version'], 'version'),
      bankSender: _regex(classifier, 'bankSender'),
      otp: _regexes(classifier, 'otp'),
      transactionVerb: _regex(classifier, 'transactionVerb'),
      loanAd: _regexes(classifier, 'loanAd'),
      promo: _regexes(classifier, 'promo'),
      reminder: _regexes(classifier, 'reminder'),
      balanceOnly: _regexes(classifier, 'balanceOnly'),
      banks: [
        for (final b in _expect<List<Object?>>(root['banks'], 'banks'))
          _bankFromJson(_expect<Map<String, Object?>>(b, 'bank')),
      ],
      templates: [
        for (final t in _expect<List<Object?>>(root['templates'], 'templates'))
          BankTemplate._fromJson(_expect<Map<String, Object?>>(t, 'template')),
      ],
    );
  }

  final int version;

  /// The gate's amount pattern (`gate.currency`).
  @internal
  final RegExp currency;
  @internal
  final RegExp bankSender;
  @internal
  final List<RegExp> otp;
  @internal
  final RegExp transactionVerb;
  @internal
  final List<RegExp> loanAd;
  @internal
  final List<RegExp> promo;
  @internal
  final List<RegExp> reminder;
  @internal
  final List<RegExp> balanceOnly;

  /// Every institution the app knows, with its sender codes.
  final List<BankInfo> banks;

  /// Tried in file order; the first match wins.
  @internal
  final List<BankTemplate> templates;
}

BankInfo _bankFromJson(Map<String, Object?> json) => BankInfo(
  id: _expect<String>(json['id'], 'id'),
  name: _expect<String>(json['name'], 'name'),
  kind: _enumValue(BankKind.values, json['kind'], 'kind'),
  senders: [
    for (final s in _expect<List<Object?>>(json['senders'], 'senders'))
      _expect<String>(s, 'senders').toUpperCase(),
  ],
  verified: _expect<bool>(json['verified'], 'verified'),
);

const _dateGroups = ['day', 'month', 'year', 'hour', 'minute', 'second'];

/// One bank SMS shape. [pattern] has the named groups `amount` (required),
/// optional `account`, `counterparty`, `upi`, `ref`, and either all of
/// [_dateGroups] or none. A template is only tried when the message contains
/// a `transactionVerb`, so its pattern need not repeat that check.
@internal
final class BankTemplate {
  BankTemplate._({
    required this.id,
    required this.rev,
    required this.bank,
    required this.senders,
    required this.direction,
    required this.method,
    required this.pattern,
    required this.groups,
  });

  factory BankTemplate._fromJson(Map<String, Object?> json) {
    final source = _expect<String>(json['pattern'], 'pattern');
    final groups = {
      for (final m in RegExp(r'\(\?<(\w+)>').allMatches(source)) m.group(1)!,
    };
    if (!groups.contains('amount')) {
      throw const FormatException(
        'Parser bundle: template pattern needs an "amount" group',
      );
    }
    if (!(groups.containsAll(_dateGroups) ||
        groups.intersection(_dateGroups.toSet()).isEmpty)) {
      throw const FormatException(
        'Parser bundle: template date groups must be all six or none',
      );
    }
    return BankTemplate._(
      id: _expect<String>(json['id'], 'id'),
      rev: _expect<int>(json['rev'], 'rev'),
      bank: _expect<String>(json['bank'], 'bank'),
      senders: [
        for (final s in _expect<List<Object?>>(json['senders'], 'senders'))
          _expect<String>(s, 'senders').toUpperCase(),
      ],
      direction: _enumValue(Direction.values, json['direction'], 'direction'),
      method: _enumValue(PaymentMethod.values, json['method'], 'method'),
      pattern: _compile(source),
      groups: groups,
    );
  }

  final String id;
  final int rev;
  final String bank;

  /// Upper-case sender codes, compared with the `bankSender` capture group.
  final List<String> senders;
  final Direction direction;
  final PaymentMethod method;
  final RegExp pattern;

  /// Named groups in [pattern]; reading an absent name from a match throws.
  final Set<String> groups;

  bool get hasDate => groups.contains('day');
}

T _enumValue<T extends Enum>(List<T> values, Object? raw, String name) {
  final value = _expect<String>(raw, name);
  for (final v in values) {
    if (v.name == value) return v;
  }
  throw FormatException('Parser bundle: unknown $name "$value"');
}

T _expect<T>(Object? value, String name) {
  if (value is T) return value;
  throw FormatException('Parser bundle: "$name" must be a $T');
}

// RegExp throws FormatException itself on an invalid pattern.
RegExp _compile(String source) =>
    RegExp(source, caseSensitive: false, dotAll: true);

RegExp _regex(Map<String, Object?> map, String key) =>
    _compile(_expect<String>(map[key], key));

List<RegExp> _regexes(Map<String, Object?> map, String key) => [
  for (final source in _expect<List<Object?>>(map[key], key))
    _compile(_expect<String>(source, key)),
];
