import 'dart:convert';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/domain/transaction.dart';
import 'package:fincy_engine/src/parse/bundle.dart';
import 'package:fincy_engine/src/parse/generic.dart';
import 'package:fincy_engine/src/parse/outcome.dart';
import 'package:fincy_engine/src/parse/parser.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  final t = DateTime.utc(2026, 12, 5, 10);
  final parser = Parser(loadBundle());
  IncomingSms sms(String sender, String body) =>
      IncomingSms(sender: sender, body: RawText(body), receivedAt: t);

  test(
    'reads amount, direction, account, payee and ref from an unknown format',
    () {
      final f = readGeneric(
        'Rs 1,250.50 debited from A/c XX4321 to ACME STORE on 01-12-26. '
        'UPI Ref 400000000012. Avl Bal Rs 9,999.00',
        bundle: loadBundle(),
        bank: 'kotak',
        receivedAt: t,
      )!;
      expect(f.amount, Paise(125050));
      expect(f.direction, Direction.debit);
      expect(f.accountLast4, '4321');
      expect(f.counterparty?.value, 'ACME STORE');
      expect(f.reference, '400000000012');
      expect(f.method, PaymentMethod.upi);
      expect(f.occurredAt, t);
    },
  );

  test('the user\'s own VPA is not the payee\'s', () {
    TransactionFacts? read(String body) =>
        readGeneric(body, bundle: loadBundle(), bank: 'kotak', receivedAt: t);
    expect(
      read(
        'Rs 100.00 debited from your VPA me@okbank to VPA shop@ybl',
      )?.upiId?.value,
      'shop@ybl',
    );
    expect(
      read('Rs 100.00 paid to VPA shop@ybl from A/c XX1234')?.upiId?.value,
      'shop@ybl',
    );
  });

  test('the balance is never taken as the amount', () {
    final f = readGeneric(
      'Avl Bal Rs 9,999.00. Rs 50 debited from A/c XX4321',
      bundle: loadBundle(),
      bank: 'kotak',
      receivedAt: t,
    )!;
    expect(f.amount, Paise(5000));
  });

  test('both or no direction verbs give unknown direction', () {
    for (final body in [
      'Rs 50 debited and Rs 50 credited A/c XX4321',
      'Rs 50 on your A/c XX4321',
    ]) {
      expect(
        readGeneric(
          body,
          bundle: loadBundle(),
          bank: 'k',
          receivedAt: t,
        )!.direction,
        Direction.unknown,
      );
    }
  });

  test(
    'no amount, a balance-only amount or an out-of-range amount gives null',
    () {
      for (final body in [
        'debited from A/c XX4321',
        'Avl Bal Rs 9,999.00 debited',
        'Rs 0 debited from A/c XX4321',
        'Rs 1,00,00,000 debited from A/c XX4321',
      ]) {
        expect(
          readGeneric(body, bundle: loadBundle(), bank: 'k', receivedAt: t),
          isNull,
          reason: body,
        );
      }
    },
  );

  test(
    'method is card for card text and other otherwise; long masks keep 4',
    () {
      final card = readGeneric(
        'Rs 10 spent on card ending 123456 at SHOP. Ref no 12345678',
        bundle: loadBundle(),
        bank: 'k',
        receivedAt: t,
      )!;
      expect(card.method, PaymentMethod.card);
      expect(card.accountLast4, '3456');
      expect(card.counterparty?.value, 'SHOP');
      final from = readGeneric(
        'Rs 10 credited. Received from RAVI KUMAR via IMPS',
        bundle: loadBundle(),
        bank: 'k',
        receivedAt: t,
      )!;
      expect(from.method, PaymentMethod.other);
      expect(from.accountLast4, isNull);
      expect(from.counterparty?.value, 'RAVI KUMAR');
      expect(from.reference, isNull);
    },
  );

  test(
    'a payee that is not a usable name falls through to the next pattern',
    () {
      final f = readGeneric(
        'Rs 10 debited to 123456789012 at MART on 01-12',
        bundle: loadBundle(),
        bank: 'k',
        receivedAt: t,
      )!;
      expect(f.counterparty?.value, 'MART');
    },
  );

  test('hasAccountMask', () {
    expect(hasAccountMask('from A/c XX1234'), isTrue);
    expect(hasAccountMask('debited Rs 5'), isFalse);
  });

  test('a payee that is the user own account is never taken', () {
    for (final body in [
      'Rs 10 debited from your Kotak A/c XX7777',
      'Rs 10 debited to your account',
      'Rs 10 debited to card XX1234',
      'Rs 10 debited to XX1234',
      'Rs 10 debited to *1234',
    ]) {
      expect(
        readGeneric(
          body,
          bundle: loadBundle(),
          bank: 'k',
          receivedAt: t,
        )!.counterparty,
        isNull,
        reason: body,
      );
    }
    final next = readGeneric(
      'Rs 10 debited to your a/c at MART on 01-12',
      bundle: loadBundle(),
      bank: 'k',
      receivedAt: t,
    )!;
    expect(next.counterparty?.value, 'MART');
  });

  test('the currency must start at a word boundary', () {
    for (final body in ['yours 100 debited', 'hours 2 debited']) {
      expect(
        readGeneric(body, bundle: loadBundle(), bank: 'k', receivedAt: t),
        isNull,
      );
    }
  });

  group('round 4 shapes', () {
    TransactionFacts read(String body, {bool bareAmount = false}) =>
        readGeneric(
          body,
          bundle: loadBundle(),
          bank: 'k',
          receivedAt: t,
          bareAmount: bareAmount,
        )!;

    test('a channel word, a currency or an amount is not a payee', () {
      expect(
        read(
          'Your A/C XX1234 has a debit by transfer of Rs 500.00 on 04Dec26',
        ).counterparty,
        isNull,
      );
      expect(
        read(
          'A/c *1234 Debited for Rs:500.00 by Mob Bk ref no 63451234',
        ).counterparty,
        isNull,
      );
      expect(
        read('A/c XX1234 credited by Rs.5,000.00 on 05-12-26').counterparty,
        isNull,
      );
    });

    test('a payer at the end of the text, or before a dot, is read', () {
      expect(
        read('Rs 500 credited to A/c XX2222 from ASHA RAO').counterparty?.value,
        'ASHA RAO',
      );
      expect(
        read(
          'Rs 500 credited to A/c XX2222 from ACME CORP. UPI:634512345678',
        ).counterparty?.value,
        'ACME CORP',
      );
    });

    test('words, times, domains and account masks are not payees', () {
      for (final body in [
        'Rs.12,500.00 is debited from A/c XXXX1234 for BillPay via NetBanking. '
            'Call 18002586161 if not done by you',
        'INR 3,500.00 spent on Bank Card XX1234 on 06-Dec-26. Avl Lmt: '
            'INR 96,500.00. To dispute, call 18001080',
        'INR 1,500.00 credited to A/c no. XX1234 on 06-12-26 at 10:10:10 IST.',
        'Rs.700.00 withdrawn at ATM from A/cX1234 on 06Dec26',
        'Rs 250 credited to A/c XX1234. Redeem at axisbank.com',
      ]) {
        expect(read(body).counterparty, isNull, reason: body);
      }
    });

    test('a hyphen after Ref or Info is read', () {
      expect(
        read(
          'INR 5,000.00 sent from A/c XX1234 To A/c xx5678 Ref-634512345680',
        ).reference,
        '634512345680',
      );
      expect(
        read(
          'INR 1,500.00 credited to A/c XX1234 on 06-12-26. Info- '
          'UPI/P2A/634512345685/ANITA. Avl Bal INR 11,500.00',
        ).counterparty?.value,
        'ANITA',
      );
    });

    test('an unlabelled 12-digit UPI reference is read', () {
      expect(
        read(
          'A/c XX1234 debit Rs.500.00 on 04-12-26 UPI/634512345678',
        ).reference,
        '634512345678',
      );
      final info = read(
        'INR 500.00 debited from A/c XX1234 by UPI. Info: '
        'UPI/P2A/634512345678/RAVI',
      );
      expect(info.reference, '634512345678');
      expect(info.counterparty?.value, 'RAVI');
    });

    test('a bare amount needs a listed bank and decimals', () {
      const body = 'A/C X1234 debited by 250.0 on 04Dec26 trf to RAVI';
      expect(
        readGeneric(body, bundle: loadBundle(), bank: 'k', receivedAt: t),
        isNull,
      );
      expect(read(body, bareAmount: true).amount, const Paise(25000));
      expect(
        readGeneric(
          'A/C X1234 debited by 04Dec26 to RAVI',
          bundle: loadBundle(),
          bank: 'k',
          receivedAt: t,
          bareAmount: true,
        ),
        isNull,
      );
    });

    test('the clear-reading rule (#166)', () {
      bool clear({
        Direction direction = Direction.debit,
        String? account = '1234',
        String? name,
        String? upi,
        String? ref,
      }) => genericCountsAlone(
        direction: direction,
        accountLast4: account,
        counterparty: name,
        upiId: upi,
        reference: ref,
      );
      expect(clear(name: 'RAVI'), isTrue);
      expect(clear(upi: 'ravi@okaxis'), isTrue);
      expect(clear(ref: '634512345678'), isTrue);
      expect(clear(), isFalse);
      expect(clear(account: null, name: 'RAVI'), isFalse);
      expect(clear(direction: Direction.unknown, name: 'RAVI'), isFalse);
    });

    test('reads rupee-sign amounts', () {
      int? paise(String body) => readGeneric(
        body,
        bundle: loadBundle(),
        bank: 'k',
        receivedAt: t,
      )?.amount.value;
      expect(paise('Received ₹480 from Rahul Kumar'), 48000);
      expect(paise('Received ₹ 480 from Rahul'), 48000);
      expect(paise('₹1,00,000.50 credited to a/c XX1234'), 10000050);
    });

    test('notification generic reading counts without an account', () {
      bool counts({required bool fromPaymentApp}) => genericCountsAlone(
        direction: Direction.credit,
        accountLast4: null,
        counterparty: 'Rahul',
        upiId: null,
        reference: null,
        fromPaymentApp: fromPaymentApp,
      );
      expect(counts(fromPaymentApp: true), isTrue);
    });

    test('sms generic reading without an account stays in review', () {
      expect(
        genericCountsAlone(
          direction: Direction.credit,
          accountLast4: null,
          counterparty: 'Rahul',
          upiId: null,
          reference: null,
        ),
        isFalse,
      );
    });

    test('a bare thank-you is stamped as a confirmation', () {
      final o = parser.parse(
        sms('AD-KOTAKB', 'Thank you! Rs 1,200.00 paid towards BESCOM bill'),
      );
      expect((o as Parsed).stamp.templateId, genericConfirmationTemplateId);
      final withAccount = parser.parse(
        sms('AD-KOTAKB', 'Rs 1,200.00 paid from A/c XX1234. Thank you'),
      );
      expect((withAccount as Parsed).stamp.templateId, genericTemplateId);
      expect(isGenericTemplateId(genericConfirmationTemplateId), isTrue);
      expect(isGenericTemplateId('hdfc_upi_sent'), isFalse);
    });
  });

  group('parser fallback', () {
    test('a generic HDFC row uses the bank string the hdfc templates use', () {
      final bundle = loadBundle();
      final templateBank = bundle.templates
          .firstWhere((x) => x.senders.contains('HDFCBK'))
          .bank;
      final o =
          parser.parse(
                sms(
                  'AD-HDFCBK',
                  'Rs 300.00 debited from A/c XX1234 on 05-12-26',
                ),
              )
              as Parsed;
      expect(o.stamp.templateId, genericTemplateId);
      expect(o.facts.bank, templateBank);
    });

    test('a bank with no template uses its institution name', () {
      final good = jsonDecode(bundleJson()) as Map<String, Object?>;
      final bare = Parser(
        ParserBundle.fromJson(jsonEncode({...good, 'templates': <Object?>[]})),
      );
      final o =
          bare.parse(
                sms(
                  'AD-HDFCBK',
                  'Rs 300.00 debited from A/c XX1234 on 05-12-26',
                ),
              )
              as Parsed;
      expect(o.facts.bank, 'HDFC Bank');
    });

    test('an unlisted sender without an account mask stays notBankSender', () {
      final o = parser.parse(sms('AD-ZZBANK', 'Rs 75 debited to TEA'));
      expect((o as NonFinancial).kind, NonFinancialKind.notBankSender);
    });

    test('an unlisted sender without a verb stays notBankSender', () {
      final o = parser.parse(sms('AD-ZZBANK', 'Your A/c XX1111 is active'));
      expect((o as NonFinancial).kind, NonFinancialKind.notBankSender);
    });

    test(
      'an unlisted sender that is not a bank pattern stays notBankSender',
      () {
        final o = parser.parse(
          sms('+919876543210', 'Rs 75 debited A/c XX1111'),
        );
        expect((o as NonFinancial).kind, NonFinancialKind.notBankSender);
      },
    );

    test('an unlisted sender OTP is still an OTP', () {
      final o = parser.parse(
        sms('AD-ZZBANK', '123456 is your OTP. Rs 75 debited A/c XX1111'),
      );
      expect((o as NonFinancial).kind, NonFinancialKind.otp);
    });

    test('a loan ad, reminder or promo is never read', () {
      final promo = parser.parse(
        sms('AD-KOTAKB', 'Rs 5000 credited offer on A/c XX7777. T&C apply'),
      );
      expect((promo as NonFinancial).kind, NonFinancialKind.promo);
    });

    test('a failed-and-refunded body is not read as a payment', () {
      final o = parser.parse(
        sms(
          'AD-SLCBNK',
          'UPI Payment of Rs. 105 to ACME has failed. Any debited amount '
              'has been refunded to A/c XX4321.',
        ),
      );
      expect(o, isA<Unknown>());
    });

    test('a known bank with an unreadable body stays Unknown', () {
      final o = parser.parse(
        sms('AD-KOTAKB', 'Amount debited from A/c XX7777'),
      );
      expect(o, isA<Unknown>());
    });

    test('a known bank body read generically is stamped generic', () {
      final o =
          parser.parse(
                sms(
                  'AD-KOTAKB',
                  'Rs 300.00 debited from your Kotak A/c XX7777',
                ),
              )
              as Parsed;
      expect(o.stamp.templateId, genericTemplateId);
      expect(o.stamp.templateRev, 1);
      expect(o.facts.bank, 'Kotak');
    });
  });
}
