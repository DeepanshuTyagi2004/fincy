import 'dart:convert';

import 'package:meta/meta.dart';

import '../domain/transaction.dart';
import '../ingest/channel.dart';
import 'banks.dart';

/// The parser's data: classifier patterns and bank templates.
/// Loaded once; a bad bundle fails here, never while parsing a message.
final class ParserBundle {
  ParserBundle._({
    required this.version,
    required this.currency,
    required this.bankSender,
    required this.otp,
    required this.creditWords,
    required this.debitWords,
    required this.completedWords,
    required this.loanAd,
    required this.promo,
    required this.reminder,
    required this.balanceOnly,
    required this.notCompleted,
    required this.banks,
    required this.notificationApps,
    required this.templates,
  });

  /// The words that name a bank: of its id and name, its initials, and the
  /// stems of its sender codes ("jkb" of JKBANK).
  late final Set<String> bankWords = {
    for (final bank in banks) ..._wordsOf(bank),
  };

  static Iterable<String> _wordsOf(BankInfo bank) sync* {
    final words = '${bank.id} ${bank.name}'.toLowerCase().split(
      RegExp('[^a-z]+'),
    )..removeWhere((w) => w.isEmpty);
    yield* words;
    final name = bank.name.toLowerCase().split(RegExp('[^a-z]+'))
      ..removeWhere((w) => w.isEmpty);
    yield name.map((w) => w[0]).join();
    for (final code in bank.senders) {
      for (var i = 3; i <= code.length; i++) {
        yield code.substring(0, i).toLowerCase();
      }
    }
  }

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
      creditWords: _anyOf(classifier, 'creditWords'),
      debitWords: _anyOf(classifier, 'debitWords'),
      completedWords: _anyOf(classifier, 'completedWords'),
      loanAd: _regexes(classifier, 'loanAd'),
      promo: _regexes(classifier, 'promo'),
      reminder: _regexes(classifier, 'reminder'),
      balanceOnly: _regexes(classifier, 'balanceOnly'),
      notCompleted: _regexes(classifier, 'notCompleted'),
      banks: [
        for (final b in _expect<List<Object?>>(root['banks'], 'banks'))
          _bankFromJson(_expect<Map<String, Object?>>(b, 'bank')),
      ],
      notificationApps: [
        for (final a in _expect<List<Object?>>(
          root['notificationApps'] ?? const <Object?>[],
          'notificationApps',
        ))
          _appFromJson(_expect<Map<String, Object?>>(a, 'notificationApp')),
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

  /// The one money vocabulary (whole words, case-insensitive): wording that
  /// moves money in. The SMS gate, `verbDirection` and the generic reader all
  /// read it, so no second list can disagree.
  @internal
  final RegExp creditWords;

  /// Wording that moves money out; see [creditWords].
  @internal
  final RegExp debitWords;

  /// Ledger verbs only (debited, credited, deducted, executed): the account
  /// itself moved money. A notice footer (a mandate, a statement, "refund will
  /// be processed") or a word like "cancelled order" does not stop a message
  /// that says so. "Paid", "sent", "transferred", "received" and "deposited"
  /// are left out: they also describe a payment that then failed ("payment
  /// sent to X was rejected", "cheque deposited ... has been returned").
  @internal
  final RegExp completedWords;
  @internal
  final List<RegExp> loanAd;
  @internal
  final List<RegExp> promo;
  @internal
  final List<RegExp> reminder;
  @internal
  final List<RegExp> balanceOnly;

  /// Failed, declined or merely scheduled: nothing was paid.
  @internal
  final List<RegExp> notCompleted;

  /// Every institution the app knows, with its sender codes.
  final List<BankInfo> banks;

  /// The apps whose notifications are read.
  final List<NotificationApp> notificationApps;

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
  emailSenders: [
    if (json['emailSenders'] != null)
      for (final s in _expect<List<Object?>>(
        json['emailSenders'],
        'emailSenders',
      ))
        _expect<String>(s, 'emailSenders').toLowerCase(),
  ],
  emailVerified: _optionalBool(json, 'emailVerified', false),
);

NotificationApp _appFromJson(Map<String, Object?> json) => NotificationApp(
  package: _expect<String>(json['package'], 'package'),
  app: _expect<String>(json['app'], 'app'),
  name: _expect<String>(json['name'], 'name'),
  bank: json['bank'] == null ? null : _expect<String>(json['bank'], 'bank'),
);

/// What a template's message is. `cardPayment` is a payment received on a
/// credit card, which later tasks treat as a transfer.
enum TemplateKind { payment, cardPayment }

const _dateGroups = ['day', 'month', 'year', 'hour', 'minute', 'second'];

/// One bank SMS shape. [pattern] has the named groups `amount` (required),
/// optional `account`, `counterparty`, `upi`, `ref`, and either all of
/// [_dateGroups] or none. A template is only tried when the message contains
/// a money word, so its pattern need not repeat that check.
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
    required this.kind,
    required this.companion,
    required this.verified,
    required this.channels,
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
      kind: json['kind'] == null
          ? TemplateKind.payment
          : _enumValue(TemplateKind.values, json['kind'], 'kind'),
      companion: _optionalBool(json, 'companion', false),
      verified: _optionalBool(json, 'verified', true),
      channels: json['channels'] == null
          ? const {Channel.sms}
          : {
              for (final c in _expect<List<Object?>>(
                json['channels'],
                'channels',
              ))
                _enumValue(Channel.values, c, 'channels'),
            },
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
  final TemplateKind kind;

  /// A shorter second SMS for a payment another template already describes.
  final bool companion;

  /// False for a template not yet checked against real messages.
  final bool verified;

  /// Which kinds of message the pattern reads; `sms` when not given.
  final Set<Channel> channels;

  bool get hasDate => groups.contains('day');
}

bool _optionalBool(Map<String, Object?> json, String name, bool fallback) =>
    json[name] == null ? fallback : _expect<bool>(json[name], name);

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

/// One pattern matching any fragment in the list. The leading `(?!)` never
/// matches, so an empty list matches nothing.
RegExp _anyOf(Map<String, Object?> map, String key) => _compile(
  '(?!)${[for (final f in _expect<List<Object?>>(map[key], key)) '|(?:${_expect<String>(f, key)})'].join()}',
);

List<RegExp> _regexes(Map<String, Object?> map, String key) => [
  for (final source in _expect<List<Object?>>(map[key], key))
    _compile(_expect<String>(source, key)),
];
