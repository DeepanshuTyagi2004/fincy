import 'dart:convert';
import 'dart:io';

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
        case 'unknown':
          expect(outcome, isA<Unknown>());
          expect((outcome as Unknown).reason.name, expected['reason']);
        default:
          fail('unknown expected outcome ${expected['outcome']}');
      }
    });
  }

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
