import 'dart:convert';

import 'package:meta/meta.dart';

/// The parser's data: classifier patterns now, bank templates in Task 4.
/// Loaded once; a bad bundle fails here, never while parsing a message.
final class ParserBundle {
  ParserBundle._({
    required this.version,
    required this.bankSender,
    required this.otp,
    required this.transactionVerb,
    required this.loanAd,
    required this.promo,
    required this.reminder,
    required this.balanceOnly,
  });

  /// Throws [FormatException] on bad JSON, a missing or mistyped key, or an
  /// invalid regex.
  static ParserBundle fromJson(String json) {
    final root = _expect<Map<String, Object?>>(jsonDecode(json), 'bundle');
    final classifier = _expect<Map<String, Object?>>(
      root['classifier'],
      'classifier',
    );
    return ParserBundle._(
      version: _expect<int>(root['version'], 'version'),
      bankSender: _regex(classifier, 'bankSender'),
      otp: _regexes(classifier, 'otp'),
      transactionVerb: _regex(classifier, 'transactionVerb'),
      loanAd: _regexes(classifier, 'loanAd'),
      promo: _regexes(classifier, 'promo'),
      reminder: _regexes(classifier, 'reminder'),
      balanceOnly: _regexes(classifier, 'balanceOnly'),
    );
  }

  final int version;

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
