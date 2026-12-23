import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/domain/transaction.dart';
import 'package:fincy_engine/src/parse/bundle.dart';
import 'package:fincy_engine/src/parse/outcome.dart';
import 'package:fincy_engine/src/parse/parser.dart';
import 'package:fincy_engine/src/parse/safety.dart';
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
          expect(parsed.stamp.bundleVersion, 12);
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
          final templateId = expected['templateId'];
          if (templateId != null) expect(parsed.stamp.templateId, templateId);
        case 'rejected':
          expect(outcome, isA<Rejected>());
          final rejected = outcome as Rejected;
          expect(rejected.reason.name, expected['reason']);
          expect(rejected.stamp.templateId, expected['templateId']);
          expect(rejected.stamp.bundleVersion, 12);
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

    test('keeps the quoted balance of an account', () {
      final outcome = parser.parse(
        sms(
          'AD-HDFCBK',
          'Rs 300.00 debited from A/c XX1234 on 05-12-26. Avl Bal Rs 9,520.00',
        ),
      );
      expect((outcome as Parsed).facts.balance, Paise(952000));
    });

    test('no account, no balance', () {
      final outcome = parser.parse(
        sms('AD-HDFCBK', 'Rs 300.00 debited on 05-12-26. Avl Bal Rs 9,520.00'),
      );
      expect((outcome as Parsed).facts.accountLast4, isNull);
      expect(outcome.facts.balance, isNull);
    });

    test('card limit is not a balance', () {
      final outcome = parser.parse(
        sms(
          'AD-HDFCBK',
          'DEAR HDFCBANK CARDMEMBER, PAYMENT OF Rs. 1853.00 RECEIVED TOWARDS '
              'YOUR CREDIT CARD ENDING WITH 6908 ON 2-12-2026.YOUR AVAILABLE '
              'LIMIT IS RS. 48000.00 Avl Lmt Rs 50,000',
        ),
      );
      expect((outcome as Parsed).facts.accountLast4, '6908');
      expect(outcome.facts.balance, isNull);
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

  test('every sender code banks really use names its bank', () {
    const codes = {
      'sbi': ['CBSSBI', 'SBIBNK', 'SBINB', 'SBIPSG'],
      'kotak': ['KOTAKD', 'KOTAKP', 'KBANKT'],
      'federal': ['FEDSMS', 'FEDSCP'],
      'indusind': ['INDUSIND', 'INDUSO'],
      'idfc': ['IDFCBK'],
      'bandhan': ['BDNSMS', 'BNDNBK'],
      'slice': ['SLICEIT'],
      'pnb': ['PNBCCD', 'PNBCRD'],
      'bob': ['BOBBNK'],
      'axis': ['AXISB'],
      'yes': ['YESBCC'],
      'rbl': ['RBLCRD'],
      'hsbc': ['HSBCIN', 'HSBCIM'],
      'scb': ['SCBANK', 'FROMSC'],
      'sib': ['SIBSMS'],
      'cub': ['CUBANK', 'CUBLTD', 'CUBUPI'],
      'karnataka': ['KBLBNK', 'KARBNK', 'KTKBNK'],
      'kvb': ['KVBANK', 'KVBUPI'],
      'tmb': ['TMBANK', 'TMBSMS', 'TMBUPI'],
      'dhanlaxmi': ['DHANBK'],
      'csb': ['CSBBNK'],
      'dcb': ['DCBANK', 'DCBBNK'],
      'dbs': ['DBSBNK'],
      'uco': ['UCOBNK'],
      'iob': ['IOBANK', 'IOBBNK', 'IOBCHN'],
      'bom': ['MAHABK'],
      'psb': ['PSBANK'],
      'jk': ['JKBANK'],
      'equitas': ['EQUTAS', 'EQBANK'],
      'ujjivan': ['UJJIVN'],
      'jana': ['JANABK'],
      'suryoday': ['SSFBNK', 'SSBFNK'],
      'utkarsh': ['UTKSFB', 'UTKBNK'],
      'esaf': ['ESAFSF'],
      'saraswat': ['SARBNK'],
      'svc': ['SVCBNK', 'SVCTXN'],
      'ippb': ['IPBMSG'],
      'dop': ['DOPBNK'],
      'nsdl_pb': ['NSDLPB'],
      'fino_pb': ['FINOBK', 'FINOPB'],
      'citi': ['CITIBK'],
      'kerala_gramin': ['KGBANK'],
      'kerala': ['KELBNK'],
    };
    final parser = Parser(loadBundle());
    for (final MapEntry(key: id, value: list) in codes.entries) {
      for (final code in list) {
        expect(parser.bankForSender('VM-$code-S')?.id, id, reason: code);
      }
    }
  });

  test('a template of a bank reads every sender code of that bank', () {
    final parser = Parser(loadBundle());
    const bodies = {
      'CBSSBI':
          'Dear UPI user A/C X1234 debited by Rs250.0 on date 04Dec26 trf to '
          'ANITA RAO Refno 634500000001',
      'KOTAKD':
          'Sent Rs.51.00 from Kotak Bank AC X1234 to ravi@okaxis on '
          '04-12-26. UPI Ref 634500000002.',
    };
    for (final MapEntry(key: code, value: body) in bodies.entries) {
      final outcome = parser.parse(sms('VM-$code', body)) as Parsed;
      expect(outcome.stamp.templateId, isNot('generic'), reason: code);
    }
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
      expect(loadBundle().version, 12);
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
        classifierWith('creditWords', '['),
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

  group('template kinds and safety checks', () {
    ParserBundle bundleWith(Map<String, Object?> extra, {String? pattern}) {
      final good = jsonDecode(bundleJson()) as Map<String, Object?>;
      return ParserBundle.fromJson(
        jsonEncode({
          'version': 2,
          'gate': good['gate'],
          'classifier': good['classifier'],
          'banks': good['banks'],
          'templates': [
            {
              'id': 't',
              'rev': 1,
              'bank': 'HDFC',
              'senders': ['HDFCBK'],
              'direction': 'debit',
              'method': 'upi',
              'pattern': pattern ?? r'(?<amount>[\d,.]+) done',
              ...extra,
            },
          ],
        }),
      );
    }

    BankTemplate templateWith(Map<String, Object?> extra) =>
        bundleWith(extra).templates.single;

    final debit = templateWith({});

    test('a template defaults to a verified, non-companion payment', () {
      expect(debit.kind, TemplateKind.payment);
      expect(debit.companion, isFalse);
      expect(debit.verified, isTrue);
    });

    test('kind, companion and verified are read from the template', () {
      final t = templateWith({
        'kind': 'cardPayment',
        'companion': true,
        'verified': false,
      });
      expect(t.kind, TemplateKind.cardPayment);
      expect(t.companion, isTrue);
      expect(t.verified, isFalse);
    });

    test('a mistyped kind or flag fails the bundle load', () {
      for (final extra in [
        {'kind': 'barter'},
        {'kind': 1},
        {'companion': 'yes'},
        {'verified': 0},
      ]) {
        expect(() => templateWith(extra), throwsFormatException);
      }
    });

    test('Parsed carries the template kind and companion flag', () {
      final p =
          Parser(
                bundleWith({'kind': 'cardPayment', 'companion': true}),
              ).parse(sms('AD-HDFCBK', '5 done credited'))
              as Parsed;
      expect(p.kind, TemplateKind.cardPayment);
      expect(p.companion, isTrue);
      final plain =
          Parser(bundleWith({})).parse(sms('AD-HDFCBK', '5 done debited'))
              as Parsed;
      expect(plain.kind, TemplateKind.payment);
      expect(plain.companion, isFalse);
    });

    test('a failed safety check gives Unknown, not a transaction', () {
      final outcome = Parser(
        bundleWith({}),
      ).parse(sms('AD-HDFCBK', '100.00 done credited'));
      expect(outcome, isA<Unknown>());
    });

    test('a template that fails safety falls back to a generic reading', () {
      for (final body in [
        'Rs 100.00 done credited A/c XX1234', // direction contradicts verb
        'Rs 100.00 done debited A/c XX1234 Avl Bal Rs 100.00', // is balance
      ]) {
        final o = Parser(bundleWith({})).parse(sms('AD-HDFCBK', body));
        expect(o, isA<Parsed>(), reason: body);
        expect((o as Parsed).stamp.templateId, 'generic');
        expect(o.facts.bank, 'HDFC');
      }
    });

    test('a template amount equal to the balance fails the safety check', () {
      expect(
        passesSafety(
          debit,
          Paise(270313),
          'An amount of INR 2,703.13 has been DEBITED from A/c XX1234. '
          'Total Avail.bal INR 2,703.13',
          loadBundle(),
        ),
        isFalse,
      );
    });

    test(
      'a debit template on a credit-verb message fails the safety check',
      () {
        expect(
          passesSafety(
            debit,
            Paise(10000),
            'Rs.100.00 credited to A/c XX1234',
            loadBundle(),
          ),
          isFalse,
        );
      },
    );

    test('a cardPayment template counts as credit', () {
      final card = templateWith({'kind': 'cardPayment'});
      const text = 'Payment of Rs.100.00 received on your card';
      expect(passesSafety(card, Paise(10000), text, loadBundle()), isTrue);
      expect(
        passesSafety(card, Paise(10000), 'Rs.100 debited', loadBundle()),
        isFalse,
      );
    });

    test('"sent you" and "sent ₹N to you" read as credits, not debits', () {
      final credit = templateWith({'direction': 'credit'});
      expect(
        passesSafety(credit, Paise(100), 'A sent ₹1 to you.', loadBundle()),
        isTrue,
      );
      expect(
        passesSafety(credit, Paise(100), 'A sent you ₹1', loadBundle()),
        isTrue,
      );
      expect(
        passesSafety(debit, Paise(100), 'A sent ₹1 to you.', loadBundle()),
        isFalse,
      );
      expect(
        passesSafety(debit, Paise(100), 'Sent ₹1 to Anita', loadBundle()),
        isTrue,
      );
    });

    test('a card bill payment wording does not count as a debit verb', () {
      final card = templateWith({'kind': 'cardPayment'});
      const text = 'paid ₹5,000 to HDFC Bank credit card. payment successful';
      expect(passesSafety(card, Paise(500000), text, loadBundle()), isTrue);
      expect(passesSafety(debit, Paise(500000), text, loadBundle()), isTrue);
    });

    test('an amount of ₹1 crore or more fails the safety check', () {
      expect(
        passesSafety(debit, Paise(1000000000), 'Rs. debited', loadBundle()),
        isFalse,
      );
      expect(
        passesSafety(debit, Paise(999999999), 'Rs. debited', loadBundle()),
        isTrue,
      );
    });

    test('a zero amount fails the safety check', () {
      expect(
        passesSafety(debit, Paise(0), 'Rs.0 debited', loadBundle()),
        isFalse,
      );
    });

    test('a normal debit passes', () {
      expect(
        passesSafety(
          debit,
          Paise(25000),
          'Rs.250.00 debited from A/c XX1234. Avl Bal Rs.1,000.00',
          loadBundle(),
        ),
        isTrue,
      );
    });

    test('balanceIn reads the balance and ignores the amount', () {
      expect(balanceIn('Avl Bal Rs.1,234.50'), Paise(123450));
      expect(balanceIn('Available balance is INR 99'), Paise(9900));
      expect(balanceIn('Rs.250 debited'), isNull);
      expect(balanceIn('Bal: Rs 1,000'), Paise(100000));
      expect(balanceIn('Avl Bal: Rs.1,000'), Paise(100000));
      expect(balanceIn('Avl. Bal. Rs. 59,899.97'), Paise(5989997));
      expect(balanceIn('Total Avail.bal INR 2,703.13'), Paise(270313));
    });

    test('verbDirection is null when both or neither verb appears', () {
      expect(verbDirection('Rs 5 debited', loadBundle()), Direction.debit);
      expect(
        verbDirection('Rs 5 refund issued', loadBundle()),
        Direction.credit,
      );
      expect(verbDirection('debited and credited', loadBundle()), isNull);
      expect(verbDirection('hello', loadBundle()), isNull);
    });
  });

  group('balances stored with a payment', () {
    Parsed parsed(String sender, String body, {Channel? via}) =>
        parser.parse(sms(sender, body)) as Parsed;

    test('an outstanding or minimum balance is not an account balance', () {
      final outstanding = parsed(
        'AD-HDFCBK',
        'Rs 300.00 debited from A/c XX1234 on 05-12-26. Outstanding balance '
            'Rs 2,000.00',
      );
      expect(outstanding.facts.accountLast4, '1234');
      expect(outstanding.facts.balance, isNull);
      final minimum = parsed(
        'AD-HDFCBK',
        'Rs 300.00 debited from A/c XX1234 on 05-12-26 for non-maintenance '
            'of minimum balance Rs 3,000.00',
      );
      expect(minimum.facts.balance, isNull);
      final minAvl = parsed(
        'AD-HDFCBK',
        'Rs 300.00 debited from A/c XX1234 on 05-12-26. Min Avl Bal '
            'Rs 3,000.00',
      );
      expect(minAvl.facts.balance, isNull);
      final due = parsed(
        'AD-HDFCBK',
        'Rs 300.00 debited from A/c XX1234 on 05-12-26. Amount due, avl bal '
            'Rs 4,000.00',
      );
      expect(due.facts.balance, isNull);
    });

    test('a plain "Bal" with no available word is not stored', () {
      final p = parsed(
        'AD-HDFCBK',
        'Rs 300.00 debited from A/c XX1234 on 05-12-26. Bal Rs 9,520.00',
      );
      expect(p.facts.balance, isNull);
    });

    test('clear balance and available balance are stored', () {
      final a = parsed(
        'AD-HDFCBK',
        'Rs 300.00 debited from A/c XX1234 on 05-12-26. Clear Bal Rs 9,520.00',
      );
      expect(a.facts.balance, Paise(952000));
      final b = parsed(
        'AD-HDFCBK',
        'Rs 300.00 debited from A/c XX1234 on 05-12-26. Available balance '
            'is Rs 9,520.00',
      );
      expect(b.facts.balance, Paise(952000));
    });

    test('a card payment never stores a balance', () {
      final p = parsed(
        'AD-HDFCBK',
        'Rs.499 spent on HDFC Bank Card x1234 at SWIGGY on '
            '2026-12-08:15:30:00. Avl Bal Rs 5,000.00',
      );
      expect(p.facts.method, PaymentMethod.card);
      expect(p.facts.accountLast4, '1234');
      expect(p.facts.balance, isNull);
    });

    test('a card-bill template never stores a balance', () {
      final p = parsed(
        'AD-HDFCBK',
        'DEAR HDFCBANK CARDMEMBER, PAYMENT OF Rs. 1853.00 RECEIVED TOWARDS '
            'YOUR CREDIT CARD ENDING WITH 6908 ON 2-12-2026. Avl Bal '
            'Rs 5,000.00',
      );
      expect(p.kind, TemplateKind.cardPayment);
      expect(p.facts.balance, isNull);
    });
  });

  group('notice words by channel', () {
    const neft =
        'Your NEFT transaction of Rs 5,000.00 from A/c XX1234 to RAVI KUMAR '
        'has been initiated. Ref 123456789012';

    test('an SMS "initiated" or "being processed" still parses', () {
      expect(parser.parse(sms('AD-HDFCBK', neft)), isA<Parsed>());
      expect(
        parser.parse(
          sms(
            'AD-HDFCBK',
            'Your payment of Rs 5,000.00 to RAVI KUMAR from A/c XX1234 is '
                'being processed. Ref 123456789012',
          ),
        ),
        isA<Parsed>(),
      );
    });

    test('a notification "initiated" is still a notice', () {
      final app = parser.notificationApp('com.phonepe.app')!;
      final outcome = parser.parseNotification(
        IncomingNotification(
          key: 'k',
          packageName: 'com.phonepe.app',
          title: RawText('Payment initiated'),
          text: RawText('Payment of ₹500 to Cafe Mocha initiated'),
          postedAt: DateTime.utc(2026, 12, 5, 10),
        ),
        app,
      );
      expect(outcome, isNot(isA<Parsed>()));
    });
  });

  group('bank names on rows', () {
    final bundle = loadBundle();

    // Every name a payment of the bank can carry on its row.
    Set<String> namesOf(BankInfo bank) => {
      bank.name,
      for (final sender in bank.senders)
        for (final t in bundle.templates)
          if (t.senders.contains(sender)) t.bank,
      parser.rowNameOf(bank),
    };

    test('every name of one bank is the same bank, never another', () {
      for (final bank in bundle.banks) {
        final names = namesOf(bank);
        for (final a in names) {
          for (final b in names) {
            expect(parser.sameBank(a, b), isTrue, reason: '$a vs $b');
          }
          for (final other in bundle.banks.where((o) => o.id != bank.id)) {
            for (final b in namesOf(other)) {
              expect(parser.sameBank(a, b), isFalse, reason: '$a vs $b');
            }
          }
        }
      }
    });

    test('SBI is one bank under both of its row names', () {
      expect(parser.sameBank('SBI', 'State Bank of India'), isTrue);
    });

    test('equal names are one bank, a name no bank has is only itself', () {
      expect(parser.sameBank('Google Pay', 'google pay'), isTrue);
      expect(parser.sameBank('Google Pay', 'PhonePe'), isFalse);
      expect(parser.sameBank('Google Pay', 'HDFC'), isFalse);
    });
  });

  test('an overdrawn available balance is stored as money owed (#92)', () {
    Paise? stored(String tail) => storedBalanceIn('Rs 1 debited. $tail');
    expect(stored('Avl Bal Rs 500.00 Dr'), Paise(-50000));
    expect(stored('Clear Bal INR 500.00DR.'), Paise(-50000));
    expect(stored('Available balance is Rs 500 (Dr)'), Paise(-50000));
    expect(stored('Avl Bal Rs 500.00 Cr'), Paise(50000));
    expect(stored('Avl Bal Rs 500.00\nDr Sharma'), Paise(50000));
    expect(stored('Avl Bal Rs 500.00. Dr Sharma'), Paise(50000));
  });
}
