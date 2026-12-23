import 'dart:io';
import 'dart:math';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:test/test.dart';

import 'support.dart';

List<String> _pages(String name) => File(
  'test/fixtures/statements/$name.txt',
).readAsStringSync().split('\n-----PAGE-----\n');

StatementReading _read(List<String> pages) =>
    readStatement(pages, loadBundle());

StatementReading _readFixture(String name) => _read(_pages(name));

DateTime _d(int y, int m, int d) => DateTime.utc(y, m, d);

void main() {
  group('reads each layout', () {
    // name, bank, rows, first (rupee paise, dir, balance), last, from, to
    final cases =
        <(String, String, int, (int, Direction, int), (int, Direction, int))>[
          (
            'hdfc',
            'hdfc',
            4,
            (12500000, Direction.credit, 22350000),
            (50000, Direction.credit, 20050000),
          ),
          (
            'sbi',
            'sbi',
            3,
            (3000000, Direction.credit, 8000000),
            (870100, Direction.debit, 7000000),
          ),
          (
            'icici',
            'icici',
            3,
            (400000, Direction.debit, 4600000),
            (600000, Direction.debit, 5000000),
          ),
          (
            'canara',
            'canara',
            3,
            (200000, Direction.debit, 2300000),
            (300000, Direction.debit, 12000000),
          ),
        ];
    for (final (name, bank, count, first, last) in cases) {
      test(name, () {
        final r = _readFixture(name);
        expect(r.bankId, bank);
        expect(r.accountLast4, '1234');
        expect(r.rows, hasLength(count));
        expect(r.unreadable, 0);
        expect(r.readable, isTrue);
        expect((
          r.rows.first.amount.value,
          r.rows.first.direction,
          r.rows.first.balance.value,
        ), first);
        expect((
          r.rows.last.amount.value,
          r.rows.last.direction,
          r.rows.last.balance.value,
        ), last);
        expect(r.from, r.rows.first.day);
        expect(r.to, r.rows.last.day);
      });
    }

    test('days are IST calendar days at UTC midnight, in order', () {
      final r = _readFixture('hdfc');
      expect(r.from, _d(2026, 12, 3));
      expect(r.to, _d(2026, 12, 5));
      expect(r.rows.map((e) => e.positionInDay), [0, 0, 0, 1]);
      expect(_readFixture('icici').from, _d(2026, 12, 1));
      expect(_readFixture('canara').to, _d(2026, 12, 10));
    });

    test('payee and reference come from the narration', () {
      final canara = _readFixture('canara').rows;
      expect(canara[0].payee?.value, 'RAVI KUMAR');
      expect(canara[0].reference, '634512345678');
      expect(canara[1].payee?.value, 'ACME CORP LTD');
      expect(canara[1].reference, 'SAL1212');
      expect(canara[2].payee, isNull);
      expect(canara[2].reference, isNull);
    });

    test('page headers and footers do not join a narration', () {
      final hdfc = _readFixture('hdfc').rows;
      expect(hdfc[1].payee, isNull);
      expect(hdfc[1].reference, isNull);
    });

    test('unknown bank gives a null bank id', () {
      final r = _read([
        'Some Co-op\n01/12/26 x 100.00 1,000.00\n02/12/26 y 50.00 1,050.00',
      ]);
      expect(r.bankId, isNull);
      expect(r.accountLast4, isNull);
    });
  });

  test('a bank name matches whole words only', () {
    String? bank(String header) => _read([
      '$header\n01/12/26 x 100.00 1,000.00\n02/12/26 y 50.00 1,050.00',
    ]).bankId;
    expect(bank('Sample Citizen Co-op'), isNull);
    expect(bank('Citi statement'), 'citi');
  });

  test('first row without opening balance is an anchor only', () {
    final r = _read([
      '01/12/2026 Salary 5,000.00 15,000.00\n02/12/2026 Tea 20.00 14,980.00',
    ]);
    expect(r.rows, hasLength(1));
    expect(r.rows.single.direction, Direction.debit);
    expect(r.rows.single.amount.value, 2000);
    expect(r.unreadable, 0);
  });

  test('Dr/Cr marker sets the first row\'s direction', () {
    final cr = _read(['01/12/2026 Deposit 500.00 Cr 5,500.00 Cr']);
    expect(cr.rows.single.direction, Direction.credit);
    expect(cr.rows.single.amount.value, 50000);
    final dr = _read(['01/12/2026 ATM 500.00Dr 4,500.00Cr']);
    expect(dr.rows.single.direction, Direction.debit);
  });

  test('multi-line narration joins the previous row', () {
    final r = _read([
      '01/12/2026 Opening Balance 1,000.00\n'
          'Opening Balance 1,000.00\n'
          '02/12/2026 UPI DEBIT 100.00 900.00\n'
          '   to MEERA SHARMA ref 123456789012',
    ]);
    expect(r.rows.single.payee?.value, 'MEERA SHARMA');
    expect(r.rows.single.reference, '123456789012');
  });

  test('a row whose amount breaks the balance chain is unreadable', () {
    final r = _read([
      'Opening Balance 1,000.00\n'
          '01/12/2026 a 500.00 1,500.00\n'
          '02/12/2026 b 700.00 2,000.00\n'
          '03/12/2026 c 300.00 2,300.00\n'
          '04/12/2026 d 0.00 2,300.00',
    ]);
    expect(r.rows.map((e) => e.amount.value), [50000, 30000]);
    expect(r.unreadable, 2);
    expect(r.readable, isTrue);
  });

  test('mostly unreadable text is not readable', () {
    final r = _read([
      '01/12/2026 a 100.00 1,000.00\n'
          '02/12/2026 b 100.00 1,100.00\n'
          '03/12/2026 c 700.00 3,000.00\n'
          '04/12/2026 d 100.00 9,000.00\n',
    ]);
    expect(r.rows, hasLength(1));
    expect(r.unreadable, 2);
    expect(r.readable, isFalse);
  });

  test('scan-like empty text gives no rows', () {
    for (final pages in [
      <String>[],
      ['', '   \n  '],
    ]) {
      final r = _read(pages);
      expect(r.rows, isEmpty);
      expect(r.readable, isFalse);
      expect(r.from, isNull);
      expect(r.to, isNull);
    }
  });

  test('non-statement dates and amounts are skipped', () {
    final r = _read([
      '31/02/2026 impossible 1.00 2.00\n'
          '01/13/2026 bad month 1.00 2.00\n'
          '05 Foo 2026 bad name 1.00 2.00\n'
          '01/12/2026 12,34.50 1,000.00\n'
          '01/12/2026 ok 1.00 2.00\n',
    ]);
    expect(r.rows, isEmpty);
  });

  group('overdraft balances (Dr is money owed)', () {
    List<(int, Direction, int)> shape(StatementReading r) => [
      for (final e in r.rows) (e.amount.value, e.direction, e.balance.value),
    ];
    const lines = [
      '01/12/2026 ATM 500.00 1,500.00 Dr',
      '02/12/2026 Deposit 2,000.00 500.00 Cr',
      '03/12/2026 Rent 800.00 300.00Dr',
    ];
    const expected = [
      (50000, Direction.debit, -150000),
      (200000, Direction.credit, 50000),
      (80000, Direction.debit, -30000),
    ];

    test('a Dr opening balance and Cr/Dr crossings keep directions', () {
      final r = _read(['Opening Balance 1,000.00 Dr\n${lines.join('\n')}']);
      expect(shape(r), expected);
      expect(r.unreadable, 0);
    });

    test('newest-first reads the same', () {
      // The oldest row is the anchor: it has no opening balance and no mark
      // of its own.
      final r = _read([lines.reversed.join('\n')]);
      expect(shape(r), expected.sublist(1));
      expect(r.unreadable, 0);
    });

    test('a row mark against the balances is unreadable', () {
      final r = _read([
        'Opening Balance 1,000.00 Cr\n'
            '01/12/2026 a 100.00 Dr 900.00 Cr\n'
            '02/12/2026 b 100.00 Dr 1,000.00 Cr\n'
            '03/12/2026 c 100.00 Cr 900.00 Cr\n'
            '04/12/2026 d 50.00 Dr 850.00 Cr\n'
            '05/12/2026 e 50.00 Dr 800.00 Cr',
      ]);
      expect(shape(r), [
        (10000, Direction.debit, 90000),
        (5000, Direction.debit, 85000),
        (5000, Direction.debit, 80000),
      ]);
      expect(r.unreadable, 2);
    });
  });

  group('newest-first statements', () {
    // Oldest-first: 1,000 -> +500 -> -200 -> -200 -> +50 (equal amounts 200).
    const forward = [
      '01/12/2026 a 1,000.00 1,000.00',
      '02/12/2026 b 500.00 1,500.00',
      '03/12/2026 c 200.00 1,300.00',
      '03/12/2026 d 200.00 1,100.00',
      '04/12/2026 e 50.00 1,150.00',
    ];

    test('read the same rows as oldest-first, directions intact', () {
      final fwd = _read([forward.join('\n')]);
      final rev = _read([forward.reversed.join('\n')]);
      List<(int, Direction, int, int)> shape(StatementReading r) => [
        for (final e in r.rows)
          (e.amount.value, e.direction, e.balance.value, e.positionInDay),
      ];
      expect(rev.rows, hasLength(fwd.rows.length));
      expect(shape(rev), shape(fwd));
      expect(rev.unreadable, 0);
      expect(rev.from, _d(2026, 12, 2));
      expect(rev.to, _d(2026, 12, 4));
    });

    test('repeated amounts do not flip a direction', () {
      final rev = _read([
        [
          '03/12/2026 c 200.00 1,000.00',
          '02/12/2026 b 200.00 1,200.00',
          '01/12/2026 a 5,000.00 1,400.00',
        ].join('\n'),
      ]);
      expect(rev.rows.map((e) => e.direction), [
        Direction.debit,
        Direction.debit,
      ]);
    });
  });

  group('UPI narrations', () {
    String? payee(String narration) => _read([
      '01/12/2026 x 100.00 1,000.00\n'
          '02/12/2026 $narration 100.00 900.00',
    ]).rows.single.payee?.value;

    test('UPI/DR/ref/NAME/bank/id/note', () {
      expect(
        payee('UPI/DR/412345678901/RAHUL KUMAR/YESB/rahul@ybl/Payment'),
        'RAHUL KUMAR',
      );
      expect(payee('UPI/CR/412345678901/ASHA ROY/SBIN/asha@sbi'), 'ASHA ROY');
      expect(payee('UPI/412345678901/MEDPLUS/HDFC'), 'MEDPLUS');
    });

    test('UPI-NAME-id-...', () {
      expect(
        payee('UPI-RAHUL KUMAR-rahul@okaxis-HDFC0000001-412345678901-Pay'),
        'RAHUL KUMAR',
      );
    });

    test('a UPI id or non-name is not a payee; other rails still read', () {
      expect(payee('UPI/DR/412345678901/rahul@ybl/YESB'), isNull);
      expect(payee('UPI/DR/412345678901//YESB'), isNull);
      expect(payee('NEFT Cr-HDFC0000001-ACME CORP-N123456789'), 'ACME CORP');
      expect(
        payee('IMPS payment to RAVI KUMAR ref 412345678901'),
        'RAVI KUMAR',
      );
    });
  });

  test('never throws', () {
    final random = Random(7);
    const alphabet = '0123456789/-., \nCrDrJanDec:XZ*₹ABCabc';
    for (var i = 0; i < 300; i++) {
      final text = String.fromCharCodes([
        for (var j = random.nextInt(200); j > 0; j--)
          alphabet.codeUnitAt(random.nextInt(alphabet.length)),
      ]);
      expect(() => _read([text, text]), returnsNormally);
    }
    for (final name in ['hdfc', 'sbi', 'icici', 'canara']) {
      final text = File(
        'test/fixtures/statements/$name.txt',
      ).readAsStringSync();
      for (var i = 0; i < 100; i++) {
        final cut = random.nextInt(text.length);
        final pages = [text.substring(0, cut), text.substring(cut)];
        expect(() => _read(pages), returnsNormally);
      }
    }
  });

  test('a Dr/Cr column after the balance is the row type, not its sign', () {
    final r = readStatement([
      'Opening Balance 10,000.00\n'
          '01-12-2026 UPI SAMPLE STORE 500.00 9,500.00 Dr\n'
          '02-12-2026 UPI SAMPLE CAFE 200.00 9,300.00 Dr\n'
          '03-12-2026 NEFT RAVI 1,000.00 10,300.00 Cr',
    ], loadBundle());
    expect(r.unreadable, 0);
    expect(r.rows.map((e) => (e.direction, e.amount)), [
      (Direction.debit, const Paise(50000)),
      (Direction.debit, const Paise(20000)),
      (Direction.credit, const Paise(100000)),
    ]);
    expect(r.rows.last.balance, const Paise(1030000));
  });

  group('dashes, signs and bracketed marks (#71)', () {
    List<(int, Direction, int)> shape(StatementReading r) => [
      for (final e in r.rows) (e.amount.value, e.direction, e.balance.value),
    ];
    StatementReading after(String opening, List<String> lines) =>
        _read(['Opening Balance $opening\n${lines.join('\n')}']);

    test('a dash in an empty column is skipped', () {
      final r = after('10,000.00', [
        '01/12/2026 a - 500.00 10,500.00',
        '02/12/2026 b 200.00 -- 10,300.00',
        '03/12/2026 c 300.00 – 10,000.00',
      ]);
      expect(shape(r), [
        (50000, Direction.credit, 1050000),
        (20000, Direction.debit, 1030000),
        (30000, Direction.debit, 1000000),
      ]);
      expect(r.unreadable, 0);
    });

    test('a signed amount gives its direction', () {
      final r = _read([
        '01/12/2026 a -500.00 9,500.00\n02/12/2026 b +200.00 9,700.00',
      ]);
      expect(shape(r), [
        (50000, Direction.debit, 950000),
        (20000, Direction.credit, 970000),
      ]);
    });

    test('(Dr) and (Cr), joined or apart, are marks', () {
      final r = after('1,000.00 (Cr)', [
        '01/12/2026 a 1,500.00 (Dr) 500.00 (Dr)',
        '02/12/2026 b 200.00(Cr.) 300.00(Dr.)',
      ]);
      expect(shape(r), [
        (150000, Direction.debit, -50000),
        (20000, Direction.credit, -30000),
      ]);
    });

    test('a minus balance is money owed', () {
      final r = after('-1,000.00', [
        '01/12/2026 a 500.00 -1,500.00',
        '02/12/2026 b 200.00 -1,300.00 Dr',
      ]);
      expect(shape(r), [
        (50000, Direction.debit, -150000),
        (20000, Direction.credit, -130000),
      ]);
    });

    test('a row whose figures cannot be read is counted as unreadable', () {
      final r = after('1,000.00', [
        '01/12/2026 a 100.00 900.00',
        '02/12/2026 b (500.00) 400.00',
        '   continued narration',
        '02/12/2026 c 100.00 300.00',
        '03/12/2026 d 50.00 250.00',
        '04/12/2026 e 250.00- 0.00*',
      ]);
      expect(r.rows.map((e) => e.amount.value), [10000, 10000, 5000]);
      // (500.00), and the trailing minus of the last row.
      expect(r.unreadable, 2);
      expect(r.rows[1].positionInDay, 1);
    });
  });
}
