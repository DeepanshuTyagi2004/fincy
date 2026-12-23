import 'dart:convert';
import 'dart:io';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/parse/outcome.dart';
import 'package:fincy_engine/src/parse/parser.dart';
import 'package:test/test.dart';

import 'support.dart';

/// A large corpus of realistic bank SMS (fake names and accounts), read by the
/// parser as it ships. Add a fixture here before changing a bank wording rule.
void main() {
  final parser = Parser(loadBundle());
  final corpus =
      (jsonDecode(File('test/fixtures/sms_corpus.json').readAsStringSync())
              as List<Object?>)
          .cast<Map<String, Object?>>();
  final receivedAt = DateTime.utc(2026, 12, 4, 10);

  /// Why [outcome] differs from [expected], or null when it matches.
  String? mismatch(ParseOutcome outcome, Map<String, Object?> expected) {
    switch (expected['outcome']) {
      case 'parsed':
        if (outcome is! Parsed) return 'expected parsed, got $outcome';
        final facts = outcome.facts;
        if (facts.amount.value != expected['amountPaise']) {
          return 'amount ${facts.amount.value}, want ${expected['amountPaise']}';
        }
        if (facts.direction.name != expected['direction']) {
          return 'direction ${facts.direction.name}, '
              'want ${expected['direction']}';
        }
        final last4 = expected['accountLast4'];
        if (last4 != null && facts.accountLast4 != last4) {
          return 'account ${facts.accountLast4}, want $last4';
        }
        final name = expected['counterparty'];
        // A written null asserts that no payee is read.
        if (expected.containsKey('counterparty') &&
            facts.counterparty?.value != name) {
          return 'counterparty ${facts.counterparty?.value}, want $name';
        }
        return null;
      case 'nonFinancial':
        if (outcome is! NonFinancial) {
          return 'expected nonFinancial, got $outcome';
        }
        return outcome.kind.name == expected['kind']
            ? null
            : 'kind ${outcome.kind.name}, want ${expected['kind']}';
      case 'notPayment':
        return outcome is Parsed
            ? 'read as a payment: ${outcome.facts.amount.value}'
            : null;
      default:
        return outcome is Unknown ? null : 'expected unknown, got $outcome';
    }
  }

  ParseOutcome read(Map<String, Object?> f) => parser.parse(
    IncomingSms(
      sender: f['sender'] as String,
      body: RawText(f['body'] as String),
      receivedAt: receivedAt,
    ),
  );

  for (final f in corpus) {
    test(f['name'] as String, () {
      final why = mismatch(read(f), f['expect'] as Map<String, Object?>);
      expect(why, isNull, reason: f['body'] as String);
    });
  }

  // The phone drops what the gate refuses, so a message the parser reads but
  // the gate does not admit is a missing payment (#1 of the 2026-12-22 audit).
  test('the gate admits every message that is a payment', () {
    final gate = GatePolicy.fromBundle(loadBundle());
    final dropped = [
      for (final f in corpus)
        if ((f['expect'] as Map)['outcome'] == 'parsed' &&
            !gate.admits(f['sender'] as String, RawText(f['body'] as String)))
          f['name'],
    ];
    expect(dropped, isEmpty);
  });

  test('corpus size, issuers and pass rate', () {
    final issuers = {for (final f in corpus) f['issuer']};
    final negatives = corpus.where(
      (f) => const {
        'nonFinancial',
        'notPayment',
      }.contains((f['expect'] as Map)['outcome']),
    );
    final passed = corpus
        .where(
          (f) => mismatch(read(f), f['expect'] as Map<String, Object?>) == null,
        )
        .length;
    // ignore: avoid_print
    print(
      'sms corpus: ${corpus.length} messages, ${issuers.length} issuers, '
      '${negatives.length} negatives, $passed passed '
      '(${(100 * passed / corpus.length).toStringAsFixed(1)}%)',
    );
    expect(corpus.length, greaterThanOrEqualTo(150));
    expect(issuers.length, greaterThanOrEqualTo(25));
    expect(negatives.length, greaterThanOrEqualTo(40));
    expect(passed, corpus.length);
  });
}
