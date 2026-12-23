import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/domain/transaction.dart';
import 'package:fincy_engine/src/parse/generic.dart';
import 'package:fincy_engine/src/parse/outcome.dart';
import 'package:fincy_engine/src/parse/parser.dart';
import 'package:fincy_engine/src/parse/safety.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  final bundle = loadBundle();
  final parser = Parser(bundle);
  final at = DateTime.utc(2026, 12, 4, 10);

  ParseOutcome read(String body, {String sender = 'VM-KOTAKB'}) => parser.parse(
    IncomingSms(sender: sender, body: RawText(body), receivedAt: at),
  );

  TransactionFacts facts(String body) => (read(body) as Parsed).facts;

  group('the balance is never the amount', () {
    test('a separate amount wins over the balance, before or after it', () {
      expect(
        facts('Rs 200.00 spent on A/c XX1234. Avl bal Rs 50.00').amount.value,
        20000,
      );
      expect(
        facts('Avl bal Rs 50.00. Rs 200.00 spent on A/c XX1234').amount.value,
        20000,
      );
    });

    test('a balance with no other amount is a balance notice', () {
      final o = read('Your A/c XX1234 balance: Rs 5,000.00 as of 04-12-26');
      expect((o as NonFinancial).kind, NonFinancialKind.balanceOnly);
      expect(balanceIsOnlyAmount('Bal in A/c XX1 is Rs 9.00'), isTrue);
      expect(balanceIsOnlyAmount('Rs 5 debited. Bal Rs 9.00'), isFalse);
      expect(balanceIsOnlyAmount('no amount here'), isFalse);
    });

    test('a balance wording with another amount is not a balance notice', () {
      final o = read('Rs 700.00 offered limit. Avl bal Rs 5,000.00');
      expect((o as NonFinancial).kind, NonFinancialKind.other);
    });

    test('a money word with only the balance quoted is not a payment', () {
      final o = read('Cheque received. Avl bal Rs 5,000.00 in A/c XX1234');
      expect(o, isA<NonFinancial>());
    });
  });

  group('Cr and Dr', () {
    Direction? dir(String t) => verbDirection(t, bundle);

    test('read as credit and debit when they stand for the direction', () {
      expect(dir('NEFT Cr-ICIC0000001-ACME-RAVI'), Direction.credit);
      expect(dir('Rs 600.00 Cr. to A/c XX1234'), Direction.credit);
      expect(dir('Rs 600.00 Dr from A/c XX1234'), Direction.debit);
      expect(dir('Cr to A/c XX1234 Rs 500'), Direction.credit);
      expect(dir('Dr. from A/c XX1234 Rs 500'), Direction.debit);
      expect(dir('Debit INR 1,250.00 Axis Bank A/c XX1234'), Direction.debit);
      expect(dir('Credit INR 2,000.00 Axis Bank A/c XX1234'), Direction.credit);
    });

    test('Cr and Dr next to the amount read as the direction', () {
      expect(dir('A/c XX1234 Dr INR 500.00'), Direction.debit);
      expect(dir('A/c XX1234 Dr with INR 500'), Direction.debit);
      expect(dir('INR 500 Dr. on A/c XX1234'), Direction.debit);
      expect(dir('Cr INR 500 to A/c XX1234'), Direction.credit);
      expect(dir('Dr. INR 500 from A/c XX1234'), Direction.debit);
    });

    test('Dr in a name is not a debit', () {
      expect(dir('Rs 400 from Dr Sharma Clinic'), isNull);
      expect(dir('credited from Dr Sharma'), Direction.credit);
    });

    test('crore is not a credit, and "Credit" is not counted twice', () {
      expect(dir('Cover of Rs 1 Cr for your family'), isNull);
      expect(dir('Rs 1 Cr sum assured'), isNull);
      expect(dir('Your credit card statement'), isNull);
      expect(dir('Rs 500 credited to A/c XX1234'), Direction.credit);
    });
  });

  group('both directions', () {
    test('name both and the direction is unknown, so the row is unsure', () {
      expect(
        verbDirection('Rs 5 debited from XX1 and credited to XX2', bundle),
        isNull,
      );
    });

    test('the account named first decides', () {
      Direction? dir(String text) => verbDirection(text, bundle);
      final f = facts(
        'Rs 1,000.00 debited from A/c XX1111 and credited to A/c XX2222',
      );
      expect(f.direction, Direction.debit);
      expect(f.accountLast4, '1111');
      expect(
        dir('A/c XX1111 is credited for Rs 5 and debited from a/c XX2222'),
        Direction.credit,
      );
      // The other side is the user's own only when "your" says so.
      expect(
        dir('Rs 5 debited from A/c XX1111 and credited to your a/c XX2222'),
        isNull,
      );
      expect(
        dir('Rs 5 debited from A/c XX1 and credited to A/c XX2, self transfer'),
        isNull,
      );
    });
  });

  group('refunds and reversals', () {
    test('a credited reversal is a credit', () {
      final f = facts('Reversal of INR 450.00 credited to A/c XX1234');
      expect(f.direction, Direction.credit);
    });

    test('a reversed debit with nothing credited stays unreadable', () {
      expect(
        read('Rs 100 debited from A/c XX1234 was reversed'),
        isA<Unknown>(),
      );
    });

    test('a failed payment that will be refunded is not completed', () {
      final o = read('Payment of Rs 500.00 failed. Money will be refunded');
      expect((o as NonFinancial).kind, NonFinancialKind.notCompleted);
    });
  });

  group('payee from wording the bank uses', () {
    String? payee(String body) => facts(body).counterparty?.value;

    test('NEFT, IMPS and RTGS credit lines name the payer', () {
      expect(
        payee(
          'Rs 100 credited to A/c XX1234 for NEFT Cr-ICIC0099999-ACME CORP-RAVI-IN1.',
        ),
        'ACME CORP',
      );
      expect(
        payee(
          'Rs 100 credited to A/c XX1234 for IMPS-ICIC0099999-ACME CORP-RAVI-IN1.',
        ),
        'ACME CORP',
      );
    });

    test('UPI lines, Info lines, towards and by', () {
      expect(
        payee('Rs 100 debited from A/c XX1234 for UPI-SWIGGY-634512345678'),
        'SWIGGY',
      );
      expect(
        payee(
          'Rs 100 credited to A/c XX1234. Info: UPI/CR/634512345678/ANITA RAO',
        ),
        'ANITA RAO',
      );
      expect(
        payee('Rs 100 credited to A/c XX1234. Info: ANITA RAO.'),
        'ANITA RAO',
      );
      expect(
        payee('Rs 100 debited from A/c XX1234 towards ZOMATO on 04-12-26'),
        'ZOMATO',
      );
      expect(
        payee('Rs 100 credited to A/c XX1234 by ACME CORP on 04-12-26'),
        'ACME CORP',
      );
    });

    test('a payment channel or the own account is never the payee', () {
      expect(payee('Rs 100 credited to A/c XX1234 by UPI'), isNull);
      expect(
        payee('Rs 100 credited to A/c XX1234 by NEFT on 04-12-26'),
        isNull,
      );
    });
  });

  group('structural gate', () {
    test('an unlisted sender still needs an account mask and a money word', () {
      expect(
        read('Rs 100 credited to A/c XX1234', sender: 'AD-FOOBAR'),
        isA<Parsed>(),
      );
      expect(
        read('Rs 100 credited. Thanks', sender: 'AD-FOOBAR'),
        isA<NonFinancial>(),
      );
    });

    test(
      'a bank SMS with an unfamiliar wording but a payment amount is read',
      () {
        final f = facts('INR 93,089.00 deposited in HDFC Bank A/c XX1234');
        expect(f.amount.value, 9308900);
        expect(f.direction, Direction.credit);
      },
    );
  });
}
