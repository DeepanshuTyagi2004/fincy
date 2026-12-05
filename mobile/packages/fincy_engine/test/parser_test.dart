import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/domain/transaction.dart';
import 'package:fincy_engine/src/parse/bundle.dart';
import 'package:fincy_engine/src/parse/outcome.dart';
import 'package:fincy_engine/src/parse/parser.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  final parser = Parser(loadBundle());
  final fixtures =
      jsonDecode(File('test/fixtures/sms.json').readAsStringSync())
          as List<Object?>;

  for (final raw in fixtures) {
    final fixture = raw as Map<String, Object?>;
    final expected = fixture['expect'] as Map<String, Object?>;
    test(fixture['name'] as String, () {
      final outcome = parser.parse(
        IncomingSms(
          sender: fixture['sender'] as String,
          body: RawText(fixture['body'] as String),
          receivedAt: DateTime.parse(fixture['receivedAt'] as String),
          inboxId: fixture['inboxId'] as int?,
        ),
      );
      switch (expected['outcome']) {
        case 'nonFinancial':
          expect(outcome, isA<NonFinancial>());
          expect((outcome as NonFinancial).kind.name, expected['kind']);
        case 'parsed':
          expect(outcome, isA<Parsed>());
          final parsed = outcome as Parsed;
          final facts = parsed.facts;
          expect(parsed.stamp.bundleVersion, 1);
          expect(facts.amount.value, expected['amountPaise']);
          expect(facts.direction.name, expected['direction']);
          expect(
            facts.occurredAt,
            DateTime.parse(expected['occurredAt'] as String),
          );
          expect(facts.occurredAt.isUtc, isTrue);
          expect(facts.bank, expected['bank']);
          expect(facts.accountLast4, expected['accountLast4']);
          expect(facts.counterparty?.value, expected['counterparty']);
          expect(facts.upiId?.value, expected['upiId']);
          expect(facts.reference, expected['reference']);
          expect(facts.method.name, expected['method']);
        case 'rejected':
          expect(outcome, isA<Rejected>());
          final rejected = outcome as Rejected;
          expect(rejected.reason.name, expected['reason']);
          expect(rejected.stamp.templateId, expected['templateId']);
          expect(rejected.stamp.bundleVersion, 1);
          expect(rejected.stamp.templateRev, 1);
        case 'unknown':
          expect(outcome, isA<Unknown>());
          expect((outcome as Unknown).reason.name, expected['reason']);
        default:
          fail('unknown expected outcome ${expected['outcome']}');
      }
    });
  }

  IncomingSms sms(String sender, String body) => IncomingSms(
    sender: sender,
    body: RawText(body),
    receivedAt: DateTime.utc(2026, 12, 5, 10),
  );

  group('classification precedence', () {
    test('an OTP that mentions "debited" stays NonFinancial(otp)', () {
      final outcome = parser.parse(
        sms(
          'AD-HDFCBK',
          '123456 is your OTP to confirm Rs 500.00 to be debited from A/c XX1234.',
        ),
      );
      expect((outcome as NonFinancial).kind, NonFinancialKind.otp);
    });

    test('a template match wins over "Avl Bal"', () {
      final body = fixtures.cast<Map<String, Object?>>().firstWhere(
        (f) => f['name'] == 'hdfc_upi_sent',
      )['body'];
      final outcome = parser.parse(
        sms('AD-HDFCBK', '$body\nAvl Bal Rs 1,000.00'),
      );
      expect(outcome, isA<Parsed>());
    });
  });

  test('a zero amount is rejected as invalidAmount', () {
    final outcome = parser.parse(
      sms(
        'AD-HDFCBK',
        'Spent Rs.0 On HDFC Bank Card 1234 At NETFLIX On 2026-12-05:09:15:00.',
      ),
    );
    expect((outcome as Rejected).reason, RejectReason.invalidAmount);
  });

  test('a long account number keeps only its last 4 digits', () {
    final outcome = parser.parse(
      sms(
        'AD-HDFCBK',
        'Spent Rs.499 On HDFC Bank Card 5522001234 At NETFLIX On 2026-12-05:09:15:00.',
      ),
    );
    expect((outcome as Parsed).facts.accountLast4, '1234');
  });

  test('parser never throws on random input', () {
    final random = Random(42);
    const extras = [
      '\n',
      '₹',
      '0',
      '1',
      '2',
      '3',
      '4',
      '5',
      '6',
      '7',
      '8',
      '9',
    ];
    String char() => random.nextInt(4) == 0
        ? extras[random.nextInt(extras.length)]
        : String.fromCharCode(32 + random.nextInt(95));
    for (var i = 0; i < 1000; i++) {
      final text = List.generate(random.nextInt(401), (_) => char()).join();
      expect(
        () => parser.parse(sms('AD-HDFCBK', text)),
        returnsNormally,
        reason: text,
      );
    }
  });

  test('Parsed and Rejected carry their parser stamp', () {
    const stamp = ParserStamp(1, 'hdfc_debit', 2);
    final facts = TransactionFacts(
      amount: const Paise(50000),
      direction: Direction.debit,
      occurredAt: DateTime.utc(2026, 12, 5),
      bank: 'HDFC',
      method: PaymentMethod.other,
    );
    expect(Parsed(facts, stamp).stamp.templateId, 'hdfc_debit');
    expect(
      const Rejected(RejectReason.invalidAmount, stamp).stamp.bundleVersion,
      1,
    );
  });

  group('bundle loading', () {
    test('exposes the version', () {
      expect(loadBundle().version, 1);
    });

    test('rejects an invalid regex', () {
      expect(
        () => ParserBundle.fromJson(
          '{"version":1,"classifier":{"bankSender":"("}}',
        ),
        throwsFormatException,
      );
    });

    test('rejects missing keys and wrong types with FormatException', () {
      final good = jsonDecode(bundleJson()) as Map<String, Object?>;
      Map<String, Object?> classifierWith(String key, Object? value) => {
        ...good,
        'classifier': {
          ...(good['classifier'] as Map<String, Object?>),
          key: value,
        },
      };

      Map<String, Object?> templateWith(String key, Object? value) => {
        'id': 't',
        'rev': 1,
        'bank': 'B',
        'senders': ['HDFCBK'],
        'direction': 'debit',
        'method': 'upi',
        'pattern': r'(?<amount>\d+)',
        key: value,
      };
      Map<String, Object?> withTemplates(List<Object?> templates) => {
        ...good,
        'templates': templates,
      };

      final broken = <Object?>[
        'not json {',
        '[]',
        {...good}..remove('version'),
        {...good, 'version': '1'},
        {...good}..remove('classifier'),
        classifierWith('bankSender', 5),
        classifierWith('otp', 'not a list'),
        classifierWith('promo', [1]),
        classifierWith('transactionVerb', '['),
        {...good}..remove('templates'),
        {...good, 'templates': 'x'},
        withTemplates([templateWith('id', 5)]),
        withTemplates([templateWith('rev', null)]),
        withTemplates([templateWith('bank', null)]),
        withTemplates([templateWith('senders', 'HDFCBK')]),
        withTemplates([
          templateWith('senders', [1]),
        ]),
        withTemplates([templateWith('direction', 'sideways')]),
        withTemplates([templateWith('direction', 1)]),
        withTemplates([templateWith('method', 'cheque')]),
        withTemplates([templateWith('pattern', '(')]),
        withTemplates([templateWith('pattern', r'Rs (?<account>\d+)')]),
        withTemplates([templateWith('pattern', r'(?<amount>\d+) (?<day>\d+)')]),
        withTemplates(['not a map']),
      ];
      for (final json in broken) {
        expect(
          () => ParserBundle.fromJson(json is String ? json : jsonEncode(json)),
          throwsFormatException,
          reason: '$json',
        );
      }
    });
  });
}
