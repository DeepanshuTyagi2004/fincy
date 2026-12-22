import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/classify/merchants.dart';
import 'package:fincy_engine/src/classify/transfers.dart';
import 'package:fincy_engine/src/parse/bundle.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  final dir = MerchantDirectory.fromJson(merchantsJson());
  final t0 = DateTime(2026, 3, 1, 10);

  TransferTxn txn(
    int id,
    Direction direction, {
    int rupees = 500,
    Duration at = Duration.zero,
    String? account,
    String? counterparty,
    String? upiId,
    String? reference,
    TemplateKind kind = TemplateKind.payment,
    bool merchant = false,
    bool byCard = false,
  }) => TransferTxn(
    id: id,
    amount: Paise(rupees * 100),
    direction: direction,
    at: t0.add(at),
    bank: 'HDFC',
    account: account,
    counterparty: counterparty,
    upiId: upiId,
    reference: reference,
    kind: kind,
    byCard: byCard,
    // As classifyAll does: one directory match per payee, passed in.
    merchant: merchant
        ? dir.byId('swiggy')
        : dir.match(counterparty: counterparty, upiId: upiId),
  );

  Map<int, TransferMark> run(List<TransferTxn> txns, {String? user}) =>
      findTransfers(txns, userName: user);

  test(
    'a debit and a credit of the same amount in two own accounts within 30 min pair up',
    () {
      final marks = run([
        txn(1, Direction.debit, account: '1111'),
        txn(
          2,
          Direction.credit,
          account: '2222',
          at: const Duration(minutes: 30),
        ),
      ]);
      expect(marks[1]!.kind, TransferKind.pair);
      expect(marks[1]!.linkedId, 2);
      expect(marks[2]!.kind, TransferKind.pair);
      expect(marks[2]!.linkedId, 1);
    },
  );

  test('beyond 30 min without a reference does not pair', () {
    expect(
      run([
        txn(1, Direction.debit, account: '1111'),
        txn(
          2,
          Direction.credit,
          account: '2222',
          at: const Duration(minutes: 31),
        ),
      ]),
      isEmpty,
    );
  });

  test('the window reaches 30 min before the debit, not 31', () {
    final marks = run([
      txn(1, Direction.debit, account: '1111', at: const Duration(minutes: 60)),
      txn(
        2,
        Direction.credit,
        account: '2222',
        at: const Duration(minutes: 30),
      ),
      txn(
        3,
        Direction.credit,
        account: '3333',
        at: const Duration(minutes: 29),
      ),
    ]);
    // The credit 30 min away pairs; the one 31 min away does not.
    expect(marks[1]!.linkedId, 2);
    expect(marks.containsKey(3), isFalse);
    expect(
      run([
        txn(
          1,
          Direction.debit,
          account: '1111',
          at: const Duration(minutes: 60),
        ),
        txn(
          2,
          Direction.credit,
          account: '2222',
          at: const Duration(minutes: 29),
        ),
      ]),
      isEmpty,
    );
  });

  test('many same-amount legs pair one to one and stay fast', () {
    final watch = Stopwatch()..start();
    final marks = run([
      for (var i = 0; i < 4000; i++) ...[
        txn(
          2 * i,
          Direction.debit,
          account: '1111',
          at: Duration(hours: 2 * i),
        ),
        txn(
          2 * i + 1,
          Direction.credit,
          account: '2222',
          at: Duration(hours: 2 * i, minutes: 5),
        ),
      ],
    ]);
    expect(marks, hasLength(8000));
    expect(marks[0]!.linkedId, 1);
    expect(marks[7999]!.linkedId, 7998);
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
  });

  test('a shared UPI reference pairs even beyond 30 min', () {
    final marks = run([
      txn(1, Direction.debit, account: '1111', reference: '600100200300'),
      txn(
        2,
        Direction.credit,
        account: '2222',
        reference: '600100200300',
        at: const Duration(hours: 5),
      ),
    ]);
    expect(marks.keys, {1, 2});
  });

  test('different amounts, unknown accounts, same direction never pair', () {
    expect(
      run([
        txn(1, Direction.debit, account: '1111'),
        txn(2, Direction.credit, account: '2222', rupees: 501),
        txn(3, Direction.credit),
        txn(4, Direction.debit, account: '3333'),
        txn(5, Direction.unknown, account: '4444'),
      ]),
      isEmpty,
    );
  });

  test('the same account never pairs with itself', () {
    expect(
      run([
        txn(1, Direction.debit, account: '2773'),
        txn(2, Direction.credit, account: '773'),
      ]),
      isEmpty,
    );
  });

  test('a debit to a known merchant never pairs', () {
    expect(
      run([
        txn(1, Direction.debit, account: '1111', merchant: true),
        txn(2, Direction.credit, account: '2222'),
      ]),
      isEmpty,
    );
  });

  test('closest in time wins, one to one', () {
    final marks = run([
      txn(1, Direction.debit, account: '1111', at: const Duration(minutes: 10)),
      txn(
        2,
        Direction.credit,
        account: '2222',
        at: const Duration(minutes: 25),
      ),
      txn(
        3,
        Direction.credit,
        account: '3333',
        at: const Duration(minutes: 12),
      ),
    ]);
    expect(marks[1]!.linkedId, 3);
    expect(marks[3]!.linkedId, 1);
    expect(marks.containsKey(2), isFalse);
  });

  test('equal gaps break by lowest debit id', () {
    final marks = run([
      txn(2, Direction.debit, account: '1111'),
      txn(1, Direction.debit, account: '3333'),
      txn(3, Direction.credit, account: '2222'),
    ]);
    expect(marks[1]!.linkedId, 3);
    expect(marks.containsKey(2), isFalse);
  });

  test('a shared reference beats a nearer unrelated credit', () {
    final marks = run([
      txn(1, Direction.debit, account: '1111', reference: '600100200300'),
      txn(2, Direction.credit, account: '2222', at: const Duration(minutes: 1)),
      txn(
        3,
        Direction.credit,
        account: '3333',
        reference: '600100200300',
        at: const Duration(minutes: 20),
      ),
    ]);
    expect(marks[1]!.linkedId, 3);
    expect(marks.containsKey(2), isFalse);
  });

  test('equal gaps between credits break by lowest credit id', () {
    final marks = run([
      txn(1, Direction.debit, account: '1111', at: const Duration(minutes: 10)),
      txn(3, Direction.credit, account: '3333'),
      txn(
        2,
        Direction.credit,
        account: '2222',
        at: const Duration(minutes: 20),
      ),
    ]);
    expect(marks[1]!.linkedId, 2);
    expect(marks.containsKey(3), isFalse);
  });

  test('own name: titles, spacing and truncation match', () {
    expect(nameMatches('Asha Verma', 'MR ASHA  VERMA'), isTrue);
    expect(nameMatches('Asha Verma', 'ASHA VE'), isTrue);
    expect(nameMatches('Asha Verma', 'ASHA V'), isFalse);
    expect(nameMatches('Asha Verma', 'ASHA SHARMA'), isFalse);
    expect(nameMatches('Asha Verma', 'ASHA'), isFalse);
    expect(nameMatches('Asha Kumari Verma', 'SHOP ASHA VERMA'), isTrue);
    expect(nameMatches('Deepanshu Tyagi', 'MR DEEPANSHU  TYAGI'), isTrue);
    expect(nameMatches('Deepanshu Tyagi', 'DEEPANSHU TY'), isTrue);
    expect(nameMatches('Deepanshu Tyagi', 'DEEPANSHU KUMAR TYAGI'), isTrue);
    expect(nameMatches('Deepanshu Kumar Tyagi', 'DEEPANSHU TYAGI'), isTrue);
    expect(nameMatches('Deepanshu Kumar Tyagi', 'DEEPANSHU KUMAR'), isFalse);
    expect(nameMatches('Ravi Kumar Singh', 'RAVI KUMAR'), isFalse);
    expect(nameMatches('Ravi Kumar Singh', 'RAVI KUMAR SINGH'), isTrue);
    expect(nameMatches('Ravi Kumar Singh', 'RAVI SI'), isTrue);
    expect(nameMatches('Deepanshu Tyagi', 'TYAGI DEEPANSHU'), isFalse);
    expect(nameMatches('Deepanshu Tyagi', 'DEEPANSHU SHARMA'), isFalse);
    expect(nameMatches('Deepanshu Tyagi', 'RAVI TYAGI'), isFalse);
    expect(nameMatches('Deepanshu Tyagi', 'DEEPANSHU'), isFalse);
  });

  test('a one-word or short name never matches', () {
    expect(nameMatches('Raj', 'RAJESH GENERAL STORE'), isFalse);
    expect(nameMatches('Raj', 'RAJ'), isFalse);
    expect(nameMatches('Al Bo', 'AL BO TRADERS'), isFalse);
    expect(nameMatches('Asha Bo', 'ASHA BO'), isFalse);
  });

  test('own name marks debits and credits, never merchants or unknown', () {
    final marks = run([
      txn(1, Direction.debit, counterparty: 'ASHA VERMA'),
      txn(2, Direction.credit, rupees: 7, counterparty: 'MRS ASHA VERMA'),
      txn(
        3,
        Direction.debit,
        rupees: 8,
        counterparty: 'ASHA VERMA',
        merchant: true,
      ),
      txn(4, Direction.unknown, rupees: 9, counterparty: 'ASHA VERMA'),
      txn(5, Direction.debit, rupees: 10, counterparty: 'ASHA SHARMA'),
      txn(6, Direction.debit, rupees: 11),
    ], user: 'Asha Verma');
    expect(marks[1]!.kind, TransferKind.ownName);
    expect(marks[2]!.kind, TransferKind.ownName);
    expect(marks.keys, {1, 2});
    expect(run([txn(1, Direction.debit, counterparty: 'ASHA VERMA')]), isEmpty);
  });

  test(
    'card payments and card-bill payees are transfers; card purchases are not',
    () {
      final marks = run([
        txn(1, Direction.credit, kind: TemplateKind.cardPayment),
        txn(2, Direction.debit, rupees: 2, counterparty: 'CRED CLUB'),
        txn(
          3,
          Direction.debit,
          rupees: 3,
          counterparty: 'SWIGGY',
          merchant: true,
        ),
        txn(4, Direction.credit, rupees: 4, counterparty: 'CRED CLUB'),
      ]);
      expect(marks[1]!.kind, TransferKind.cardBill);
      expect(marks[2]!.kind, TransferKind.cardBill);
      expect(marks.keys, {1, 2});
    },
  );

  test('card bill beats pair beats own name', () {
    final marks = run([
      txn(1, Direction.debit, account: '1111', counterparty: 'CRED CLUB'),
      txn(2, Direction.credit, account: '2222'),
      txn(
        3,
        Direction.debit,
        rupees: 9,
        account: '1111',
        counterparty: 'ASHA VERMA',
      ),
      txn(4, Direction.credit, rupees: 9, account: '2222'),
    ], user: 'Asha Verma');
    expect(marks[1]!.kind, TransferKind.cardBill);
    expect(marks.containsKey(2), isFalse);
    expect(marks[3]!.kind, TransferKind.pair);
    expect(marks[4]!.kind, TransferKind.pair);
  });

  group('a card-bill receipt claims the bank debit that paid it (#11)', () {
    TransferTxn receipt(
      int id, {
      Duration at = const Duration(hours: 2),
      String? reference,
    }) => txn(
      id,
      Direction.credit,
      account: '9999',
      at: at,
      reference: reference,
      kind: TemplateKind.cardPayment,
    );

    TransferTxn debit(
      int id, {
      Duration at = Duration.zero,
      String? counterparty = 'XYZ PAYMENTS',
      String? account = '1111',
      String? reference,
      int rupees = 500,
      bool byCard = false,
    }) => txn(
      id,
      Direction.debit,
      at: at,
      counterparty: counterparty,
      account: account,
      reference: reference,
      rupees: rupees,
      byCard: byCard,
    );

    test('an unknown payee of the same amount is the bill', () {
      final marks = run([debit(1), receipt(2)]);
      expect(marks[1]!.kind, TransferKind.cardBill);
      expect(marks[2]!.kind, TransferKind.cardBill);
    });

    test('from 1 hour after the receipt back to 3 days before it', () {
      const day = Duration(days: 1);
      for (final (gap, claimed) in [
        (day * 3, true),
        (day * 3 + const Duration(minutes: 1), false),
        (const Duration(hours: -1), true),
        (const Duration(hours: -1, minutes: -1), false),
      ]) {
        final marks = run([debit(1), receipt(2, at: gap)]);
        expect(marks.containsKey(1), claimed, reason: '$gap');
      }
    });

    test('a shared reference claims at any distance and goes first', () {
      final marks = run([
        debit(1, reference: 'R1'),
        debit(2, at: const Duration(days: 9)),
        receipt(3, at: const Duration(days: 9, hours: 1), reference: 'R1'),
      ]);
      expect(marks.keys, unorderedEquals([1, 3]));
    });

    test('only the nearest debit is claimed', () {
      final marks = run([
        debit(1),
        debit(2, at: const Duration(hours: 1)),
        receipt(3),
      ]);
      expect(marks.keys, unorderedEquals([2, 3]));
    });

    test('two receipts of one bill claim one debit', () {
      final marks = run([
        debit(1),
        debit(2, at: const Duration(hours: 1)),
        receipt(3),
        receipt(4, at: const Duration(hours: 3)),
      ]);
      expect(marks.containsKey(1), isFalse);
    });

    test('a debit known as the bill already leaves others alone', () {
      final marks = run([
        debit(1, counterparty: 'CRED CLUB'),
        debit(2, at: const Duration(hours: 1)),
        receipt(3),
      ]);
      expect(marks.containsKey(2), isFalse);
    });

    test('never a known merchant, a card spend, the card itself or another '
        'amount', () {
      for (final d in [
        txn(1, Direction.debit, counterparty: 'SWIGGY', merchant: true),
        debit(1, byCard: true),
        debit(1, account: '9999'),
        debit(1, rupees: 501),
      ]) {
        expect(run([d, receipt(2)]).keys, [2]);
      }
    });
  });
}
