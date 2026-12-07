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
          expect(parsed.stamp.bundleVersion, 2);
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
          expect(rejected.stamp.bundleVersion, 2);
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

  test('parser never throws on mutated fixture bodies', () {
    final random = Random(42);
    final digitRun = RegExp(r'\d+');
    final date = RegExp(r'\d{2}[-/]\d{2}[-/]\d{2}');
    String mutate(String body) {
      final i = random.nextInt(body.length);
      switch (random.nextInt(5)) {
        case 0:
          return body.replaceRange(i, i + 1, '');
        case 1:
          return body.replaceRange(i, i + 1, body[i] * 2);
        case 2:
          final j = random.nextInt(body.length);
          final chars = body.split('');
          final tmp = chars[i];
          chars[i] = chars[j];
          chars[j] = tmp;
          return chars.join();
        case 3:
          final runs = digitRun.allMatches(body).toList();
          if (runs.isEmpty) return body;
          final run = runs[random.nextInt(runs.length)];
          return body.replaceRange(run.start, run.end, '9' * 50);
        default:
          return body.replaceFirst(date, '99-99-99');
      }
    }

    for (final raw in fixtures) {
      final fixture = raw as Map<String, Object?>;
      final outcome = (fixture['expect'] as Map)['outcome'];
      if (outcome != 'parsed' && outcome != 'rejected') continue;
      for (var n = 0; n < 200; n++) {
        final body = mutate(fixture['body'] as String);
        expect(
          () => parser.parse(sms(fixture['sender'] as String, body)),
          returnsNormally,
          reason: '${fixture['name']}: $body',
        );
      }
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

  group('date ranges', () {
    ParseOutcome cardSpent(String date) => parser.parse(
      sms(
        'AD-HDFCBK',
        'Spent Rs.499 On HDFC Bank Card 1234 At NETFLIX On $date.',
      ),
    );

    test('impossible dates are rejected as invalidDate', () {
      for (final date in [
        '2026-11-31:09:15:00',
        '2026-02-29:09:15:00',
        '2026-12-05:24:15:00',
      ]) {
        expect(
          (cardSpent(date) as Rejected).reason,
          RejectReason.invalidDate,
          reason: date,
        );
      }
    });

    test('a leap day is accepted', () {
      expect(cardSpent('2028-02-29:09:15:00'), isA<Parsed>());
    });
  });

  test('a hyphenless sender resolves to its bank code', () {
    final parser = Parser(loadBundle());
    expect(parser.bankForSender('ADHDFCBKS')?.id, 'hdfc');
    expect(parser.bankForSender('VMCANBNK')?.id, 'canara');
    expect(parser.bankForSender('JD-SLCEIT-S')?.id, 'slice');
    expect(parser.bankForSender('AD-ZZZZZZ'), isNull);
  });

  test('the bundle lists banks with unique sender codes', () {
    final banks = loadBundle().banks;
    expect(banks.length, greaterThanOrEqualTo(25));
    final codes = [for (final b in banks) ...b.senders];
    expect(codes.toSet().length, codes.length);
  });

  group('bundle shapes that load but could break parsing', () {
    Parser parserFor({
      String bankSender = r'^[A-Z]{2}-([A-Z0-9]{3,9})$',
      required String pattern,
    }) {
      final good = jsonDecode(bundleJson()) as Map<String, Object?>;
      return Parser(
        ParserBundle.fromJson(
          jsonEncode({
            'version': 1,
            'gate': good['gate'],
            'classifier': {
              ...(good['classifier'] as Map<String, Object?>),
              'bankSender': bankSender,
            },
            'banks': good['banks'],
            'templates': [
              {
                'id': 't',
                'rev': 1,
                'bank': 'HDFC',
                'senders': ['HDFCBK'],
                'direction': 'debit',
                'method': 'upi',
                'pattern': pattern,
              },
            ],
          }),
        ),
      );
    }

    const datePattern =
        r'debited (?<amount>\d+) on (?<day>\d+)-(?<month>\d+)-(?<year>\d+) '
        r'(?<hour>\d+):(?<minute>\d+):(?<second>\d+)';

    test('an optional amount group that is absent is invalidAmount', () {
      final outcome = parserFor(
        pattern: r'debited(?: Rs (?<amount>\d+))?',
      ).parse(sms('AD-HDFCBK', 'debited'));
      expect((outcome as Rejected).reason, RejectReason.invalidAmount);
    });

    test('a date group too large for an int is invalidDate', () {
      final p = parserFor(pattern: datePattern);
      for (final body in [
        'debited 5 on ${'9' * 30}-12-26 10:00:00',
        'debited 5 on 05-12-${'9' * 30} 10:00:00',
        'debited 5 on 05-12-99999999999 10:00:00',
      ]) {
        expect(
          (p.parse(sms('AD-HDFCBK', body)) as Rejected).reason,
          RejectReason.invalidDate,
          reason: body,
        );
      }
    });

    test('a bankSender pattern without a capture group is not a bank', () {
      final outcome = parserFor(
        bankSender: r'^[A-Z]{2}-HDFCBK$',
        pattern: r'debited (?<amount>\d+)',
      ).parse(sms('AD-HDFCBK', 'debited 5'));
      expect((outcome as NonFinancial).kind, NonFinancialKind.notBankSender);
    });
  });

  group('bundle loading', () {
    test('exposes the version', () {
      expect(loadBundle().version, 2);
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
        {...good}..remove('gate'),
        {
          ...good,
          'gate': {'currency': 5},
        },
        {
          ...good,
          'gate': {'currency': '['},
        },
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
