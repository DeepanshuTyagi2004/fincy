import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/domain/counterparty.dart';
import 'package:fincy_engine/src/domain/time.dart';
import 'package:fincy_engine/src/domain/transaction.dart';
import 'package:test/test.dart';

void main() {
  group('Paise.tryParseRupees', () {
    test('parses plain, Indian and western grouped amounts', () {
      expect(Paise.tryParseRupees('250.00'), const Paise(25000));
      expect(Paise.tryParseRupees('1,00,000.00'), const Paise(10000000));
      expect(Paise.tryParseRupees('12,345,678.00'), const Paise(1234567800));
      expect(Paise.tryParseRupees('1,499'), const Paise(149900));
      expect(Paise.tryParseRupees('499'), const Paise(49900));
      expect(Paise.tryParseRupees('1234.5'), const Paise(123450));
      expect(Paise.tryParseRupees('0.00'), const Paise(0));
    });

    test('rejects malformed amounts', () {
      for (final bad in [
        '',
        '1,2,3.00',
        '1.234',
        '12,34',
        ',100',
        '1,000.',
        'abc',
        '-5',
      ]) {
        expect(Paise.tryParseRupees(bad), isNull, reason: bad);
      }
    });

    test('returns null instead of throwing or wrapping on overflow', () {
      expect(Paise.tryParseRupees('9' * 30), isNull);
      expect(Paise.tryParseRupees('92233720368547758.08'), isNull);
      expect(Paise.tryParseRupees('92233720368547759'), isNull);
      expect(
        Paise.tryParseRupees('92233720368547758.07'),
        const Paise(9223372036854775807),
      );
      expect(
        Paise.tryParseRupees('90,00,00,00,000.00'),
        const Paise(9000000000000),
      );
    });

    test('adds with integer arithmetic', () {
      expect(const Paise(100) + const Paise(250), const Paise(350));
    });
  });

  group('time', () {
    test('converts IST to UTC and builds IST month ranges', () {
      expect(
        istToUtc(
          year: 2026,
          month: 12,
          day: 5,
          hour: 18,
          minute: 49,
          second: 7,
        ),
        DateTime.utc(2026, 12, 5, 13, 19, 7),
      );
      final dec = istMonthRangeUtc(2026, 12);
      expect(dec.fromUtc, DateTime.utc(2026, 11, 30, 18, 30));
      expect(dec.toUtc, DateTime.utc(2026, 12, 31, 18, 30));
      expect(
        istMonthRangeUtc(2026, 1).fromUtc,
        DateTime.utc(2025, 12, 31, 18, 30),
      );
    });
  });

  group('ledger classification', () {
    test('maps direction to class and signed effect', () {
      expect(ledgerClassOf(Direction.debit), LedgerClass.spend);
      expect(ledgerClassOf(Direction.credit), LedgerClass.income);
      expect(ledgerClassOf(Direction.unknown), LedgerClass.needsReview);
      expect(
        ledgerEffectOf(LedgerClass.spend, const Paise(500)),
        const Paise(-500),
      );
      expect(
        ledgerEffectOf(LedgerClass.income, const Paise(500)),
        const Paise(500),
      );
      expect(
        ledgerEffectOf(LedgerClass.needsReview, const Paise(500)),
        const Paise(0),
      );
      expect(
        ledgerEffectOf(LedgerClass.transfer, const Paise(500)),
        const Paise(0),
      );
    });

    test('transaction facts hold parsed fields', () {
      final facts = TransactionFacts(
        amount: const Paise(500),
        direction: Direction.debit,
        occurredAt: DateTime.utc(2026),
        bank: 'HDFC',
        method: PaymentMethod.upi,
      );
      expect(facts.amount, const Paise(500));
      expect(facts.accountLast4, isNull);
      expect(facts.counterparty, isNull);
      expect(facts.upiId, isNull);
      expect(facts.reference, isNull);
    });
  });

  group('privacy and identifiers', () {
    test('RawText hides its content from toString', () {
      expect(RawText('secret 123').toString(), 'RawText(length: 10)');
      expect(RawText('secret 123').length, 10);
      expect(RawText('secret 123').reveal(), 'secret 123');
    });

    test('CounterpartyName normalises and rejects unsafe names', () {
      expect(CounterpartyName.tryFrom('  CHAI   POINT ')!.value, 'CHAI POINT');
      expect(CounterpartyName.tryFrom(''), isNull);
      expect(CounterpartyName.tryFrom('A' * 65), isNull);
      expect(CounterpartyName.tryFrom('ACC 1234567890'), isNull);
      expect(CounterpartyName.tryFrom('4111 1111 1111 1111'), isNull);
      expect(CounterpartyName.tryFrom('9876-543-210'), isNull);
      expect(CounterpartyName.tryFrom('SHOP 24 7'), isNotNull);
    });

    test('UpiId lower-cases and validates', () {
      expect(UpiId.tryParse('Rahul.K@OKICICI')!.value, 'rahul.k@okicici');
      expect(UpiId.tryParse('no-at-sign'), isNull);
      expect(UpiId.tryParse('a@b1'), isNull);
    });

    test('IncomingSms requires a UTC receive time', () {
      final sms = IncomingSms(
        sender: 'AD-HDFCBK',
        body: RawText('x'),
        receivedAt: DateTime.utc(2026),
      );
      expect(sms.inboxId, isNull);
      expect(
        () => IncomingSms(
          sender: 'AD-HDFCBK',
          body: RawText('x'),
          receivedAt: DateTime(2026),
        ),
        throwsA(isA<AssertionError>()),
      );
    });
  });
}
