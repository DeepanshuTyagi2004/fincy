/// Bugs found by the audit of 2026-12-25.
library;

import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/domain/counterparty.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  late FincyEngine engine;
  setUp(() async => engine = await openTestEngine());
  tearDown(() => engine.close());

  Future<List<LedgerEntry>> ledger() => engine.watchLedger().first;
  IncomingSms sms(String sender, String body, DateTime at) => IncomingSms(
    sender: sender,
    receivedAt: at,
    inboxId: null,
    body: RawText(body),
  );
  final at = DateTime.utc(2026, 12, 4, 10);

  test(
    'a statement line is not the payment of the day before with another reference',
    () async {
      await engine.ingest([
        smsOf(
          'Rs 20.00 debited from A/c XX1234 to CHAI POINT. UPI Reference '
          'number 636511111111',
          DateTime.utc(2026, 12, 31, 6),
        ),
      ]);
      final bank = (await ledger()).single.bank;
      StatementReading statement(DateTime day, String reference) =>
          StatementReading(
            bankId: null,
            accountLast4: '1234',
            from: day,
            to: day,
            rows: [
              StatementRow(
                day: day,
                amount: const Paise(2000),
                direction: Direction.debit,
                balance: const Paise(98000),
                payee: CounterpartyName.tryFrom('CHAI POINT'),
                reference: reference,
                positionInDay: 0,
              ),
            ],
            unreadable: 0,
          );
      Future<int> import(StatementReading r) =>
          engine.importStatement(r, bank: bank, accountLast4: '1234');

      // The same payment, dated a day later by the bank.
      final day = DateTime.utc(2027, 1, 1);
      expect(await import(statement(day, '636511111111')), 0);
      expect(await import(statement(day, '700122222222')), 1);
      expect((await engine.monthSummary(2027, 1)).spend, const Paise(2000));
    },
  );

  group('a payment the user answered about', () {
    Future<int> hdfc(String text) async {
      await engine.ingest([sms('VM-HDFCBK', text, at)]);
      return (await ledger()).single.id;
    }

    test('stays counted beside another of its amount', () async {
      final id = await hdfc(
        'Rs.250.00 debited from HDFC Bank A/c XX1234 on 04-12-26 towards '
        'SURESH TAILORS. Avl bal: Rs.22,310.55',
      );
      await engine.setCategory(id, 'shopping');
      await engine.ingest([
        sms(
          'VM-HDFCBK',
          'Sent Rs.250.00 From HDFC Bank A/C *1234 To RAMESH TEA STALL On '
              '04/12/26 Ref 633812345678 Not You? Call 18002586161/SMS BLOCK '
              'UPI to 7308080808',
          at.add(const Duration(minutes: 5)),
        ),
      ]);
      expect((await engine.monthSummary(2026, 12)).spend, const Paise(50000));
    });

    test('is no self-transfer once it is split', () async {
      final id = await hdfc(
        'Sent Rs.500.00 From HDFC Bank A/C *1234 To RAMESH TAILORS On '
        '04/12/26 Ref 633812345678 Not You? Call 18002586161/SMS BLOCK UPI '
        'to 7308080808',
      );
      await engine.setSplitShare(
        id,
        splitId: 's',
        myShare: const Paise(25000),
        splitAmount: const Paise(50000),
      );
      await engine.ingest([
        sms(
          'VM-CANBNK',
          'An amount of INR 500.00 has been CREDITED to your account XXX111 '
              'on 04/12/2026.Total Avail.bal INR 900.00.- Canara Bank',
          at.add(const Duration(minutes: 20)),
        ),
      ]);
      final month = await engine.monthSummary(2026, 12);
      expect(month.spend, const Paise(25000));
      expect(month.income, const Paise(50000));
    });
  });

  test('Undo puts back the category changed on a cash part', () async {
    await engine.ingest([
      smsOf(
        'Rs 500.00 debited from A/c XX1234 to RAMESH KUMAR. UPI Reference '
        'number 634511111111',
        DateTime.utc(2026, 12, 5, 6),
      ),
    ]);
    final id = (await ledger()).single.id;
    await engine.setCategory(id, 'food');
    await engine.setSplitShare(
      id,
      splitId: 's1',
      myShare: const Paise(60000),
      splitAmount: const Paise(80000),
    );
    final cash = (await ledger()).singleWhere((e) => e.cashPartOf != null).id;
    final before = await engine.captureAnswer(cash);
    await engine.setCategory(cash, 'travel');
    await engine.restoreAnswer(before);
    expect((await ledger()).map((e) => e.category).toSet(), {'food'});
  });

  group('message wording', () {
    Future<LedgerEntry?> read(
      String text, {
      String sender = 'VM-HDFCBK',
    }) async {
      await engine.ingest([sms(sender, text, at)]);
      return (await ledger()).firstOrNull;
    }

    test('an offer line under a finished debit does not drop it', () async {
      final e = await read(
        'Rs.299.00 debited from HDFC Bank A/c XX1234 on 04-12-26 for JIO '
        'PREPAID. You saved Rs.50 with offer! Avl bal Rs.4,000',
      );
      expect(e?.amount, const Paise(29900));
      expect(e?.direction, Direction.debit);
    });

    test('an offer with no finished debit is still none', () async {
      for (final text in [
        'Offer! Get Rs.100 cashback when Rs.500 is debited from HDFC Bank A/c '
            'XX1234 this week. T&C apply',
        'Pay Rs.500 from HDFC Bank A/c XX1234 and win a cashback offer. '
            'Rs.50 will be credited.',
      ]) {
        expect(await read(text), isNull, reason: text);
      }
    });

    test('a sum of past spending with an offer is no payment', () async {
      for (final text in [
        'Rs.12,000 spent on your HDFC Bank Credit Card XX1234 in Nov. Reach '
            'Rs.20,000 by 31 Dec and unlock 5% cashback. T&C apply',
        'Rs.12,000 spent on your HDFC Bank Credit Card ending 1234 in '
            'November. Spend Rs.8,000 more by 31 December and get Rs.500 '
            'cashback. T&C apply',
        'You have sent Rs.500 from HDFC Bank A/c XX1234 to 3 friends this '
            'week. Send to 2 more and win cashback.',
        'Congratulations! For Rs.2,000 spent on HDFC Bank Credit Card XX1234 '
            'at AMAZON, you have won Rs.100 cashback.',
        'You have spent INR 20,000 on HDFC Bank Credit Card XX4321 since '
            '01-11-26. Spend INR 10,000 more by 31-12-26 to earn INR 500 '
            'cashback',
        "You've spent Rs.5,000.00 on your HDFC Bank Credit Card XX1234 this "
            'month. Spend Rs.5,000 more and get 10% cashback. T&C apply',
      ]) {
        expect(await read(text), isNull, reason: text);
      }
    });

    test('a payee whose name starts like EMI keeps it', () async {
      final e = await read(
        'Rs.500.00 debited from HDFC Bank A/c XX1234 on 04-12-26 towards '
        'EMISHA SHARMA. Avl bal: Rs.22,310.55',
      );
      expect(e?.counterparty, 'EMISHA SHARMA');
    });

    test('an amount in lakh or crore is read whole', () async {
      final e = await read(
        'Rs. 1.5 Lakh credited to your Kotak Bank a/c XX3344 on 04-12-26 by '
        'NEFT from ACME LTD.',
        sender: 'VM-KOTAKB',
      );
      expect(e?.amount, const Paise(15000000));
    });

    test('a matured deposit is read by the amount credited', () async {
      final e = await read(
        'FD of Rs.1,00,000.00 closed. Rs.1,07,250.00 credited to HDFC Bank '
        'A/c XX1234 on 04-12-26.',
      );
      expect(e?.amount, const Paise(10725000));
    });

    test('an EMI offer is not the payee', () async {
      final e = await read(
        'Rs.12,000.00 spent on HDFC Bank Credit Card XX4321 at CROMA on '
        '04-12-26. Convert to EMI at 1.2% p.m. Click hdfc.io/emi',
      );
      expect(e?.counterparty, 'CROMA');
    });
  });
}
