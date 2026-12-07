import 'package:fincy_engine/fincy_engine.dart';
import 'package:test/test.dart';

// 2026-12-07 is a Monday. Weeks below count back from then.
final _now = DateTime.utc(2026, 12, 7, 6);
var _nextId = 0;

PatternTxn _txn(
  DateTime at,
  int paise, {
  String? payee,
  bool p2p = true,
  String? merchantId,
}) => PatternTxn(
  id: _nextId++,
  paise: paise,
  atIst: at,
  payeeKey: payee,
  p2p: p2p,
  merchantId: merchantId,
);

/// A Monday-to-Friday date [week] weeks before 2026-11-02 (a Monday).
DateTime _day(int week, int weekday, int hour, [int minute = 0]) =>
    DateTime(2026, 11, 2 - 7 * week + weekday - 1, hour, minute);

/// 12 weekday payments over 4 weeks to 12 different people.
List<PatternTxn> _rides({
  required int hour,
  required int minute,
  required int base,
}) => [
  for (var i = 0; i < 12; i++)
    _txn(
      _day(i % 4, 1 + i % 5, hour + i % 2, minute + i),
      base + i * 1000,
      payee: 'person$i',
    ),
];

PatternCandidate _only(List<PatternCandidate> found, PatternKind kind) =>
    found.singleWhere((c) => c.kind == kind);

void main() {
  group('rides', () {
    test('weekday morning payments to new people become a rides candidate', () {
      final txns = _rides(hour: 8, minute: 10, base: 8000);
      final c = _only(detectPatterns(txns, nowUtc: _now), PatternKind.rides);
      expect(c.category, 'transport');
      expect(c.status, PatternStatus.suggested);
      expect(c.evidence, 12);
      expect(c.rule!.weekdays, {1, 2, 3, 4, 5});
      expect(c.rule!.startHour, 8);
      expect(c.rule!.endHour, 11);
      expect(c.rule!.scope, PayeeScope.newPayees);
      // Nearest-rank p10 and p90 of 8000..19000 step 1000.
      expect(c.rule!.minPaise, 9000);
      expect(c.rule!.maxPaise, 18000);
      expect(c.facts['count'], 12);
      expect(c.facts['medianPaise'], 13500);
      expect(c.id, patternId(PatternKind.rides, c.rule));
    });

    test('a different user with evening rides gets an evening window', () {
      final txns = _rides(hour: 18, minute: 0, base: 20000);
      final c = _only(detectPatterns(txns, nowUtc: _now), PatternKind.rides);
      expect(c.rule!.startHour, 18);
      expect(c.rule!.endHour, 21);
      expect(c.rule!.minPaise, 21000);
      expect(c.rule!.maxPaise, 30000);
    });

    test('a user with both morning and evening rides gets two candidates', () {
      final txns = [
        ..._rides(hour: 8, minute: 0, base: 8000),
        ..._rides(
          hour: 18,
          minute: 0,
          base: 20000,
        ).map((t) => _txn(t.atIst, t.paise, payee: 'e${t.payeeKey}')),
      ];
      final rides = detectPatterns(
        txns,
        nowUtc: _now,
      ).where((c) => c.kind == PatternKind.rides).toList();
      expect(rides.map((c) => c.rule!.startHour), [8, 18]);
    });

    test('fewer than 8 payments or under 3 weeks gives nothing', () {
      final few = _rides(hour: 8, minute: 10, base: 8000).take(7).toList();
      expect(
        detectPatterns(
          few,
          nowUtc: _now,
        ).where((c) => c.kind == PatternKind.rides),
        isEmpty,
      );
      final twoWeeks = [
        for (var i = 0; i < 10; i++)
          _txn(_day(i % 2, 1 + i % 5, 8, i), 9000, payee: 'p$i'),
      ];
      expect(
        detectPatterns(
          twoWeeks,
          nowUtc: _now,
        ).where((c) => c.kind == PatternKind.rides),
        isEmpty,
      );
    });

    test('repeated payees are not rides', () {
      final txns = [
        for (var i = 0; i < 12; i++)
          _txn(
            _day(i % 4, 1 + i % 5, 8, i),
            9000 + i * 100,
            payee: 'p${i % 2}',
          ),
      ];
      expect(
        detectPatterns(
          txns,
          nowUtc: _now,
        ).where((c) => c.kind == PatternKind.rides),
        isEmpty,
      );
    });

    test('weekend, merchant and old payments are ignored', () {
      final txns = [
        for (var i = 0; i < 12; i++)
          _txn(_day(i % 4, 6, 8, i), 9000, payee: 'w$i'),
        for (var i = 0; i < 12; i++)
          _txn(_day(i % 4, 2, 8, i), 9000, payee: 'm$i', p2p: false),
        for (var i = 0; i < 12; i++)
          _txn(DateTime(2026, 1, 5 + i % 3, 8), 9000, payee: 'o$i'),
      ];
      expect(
        detectPatterns(
          txns,
          nowUtc: _now,
        ).where((c) => c.kind == PatternKind.rides),
        isEmpty,
      );
    });

    test('a payment with no payee key counts as a new payee', () {
      final txns = [
        for (var i = 0; i < 12; i++) _txn(_day(i % 4, 1 + i % 5, 8, i), 9000),
      ];
      expect(
        detectPatterns(
          txns,
          nowUtc: _now,
        ).where((c) => c.kind == PatternKind.rides),
        hasLength(1),
      );
    });

    test('ISO weeks across a year boundary count as separate weeks', () {
      // 2025-12-29 (Mon, ISO 2026-W01), 2026-01-05, 2026-01-12, 2025-12-22.
      final txns = [
        for (final d in [
          DateTime(2025, 12, 22),
          DateTime(2025, 12, 29),
          DateTime(2026, 1, 5),
          DateTime(2026, 1, 12),
        ])
          for (var i = 0; i < 3; i++)
            _txn(
              d.add(Duration(hours: 8, minutes: i)),
              9000,
              payee: 'y$i${d.day}',
            ),
      ];
      final found = detectPatterns(
        txns,
        nowUtc: DateTime.utc(2026, 2, 1),
      ).where((c) => c.kind == PatternKind.rides);
      expect(found, hasLength(1));
    });
  });

  group('regular payee', () {
    test('a regular lunch payee suggests food', () {
      final txns = [
        for (var i = 0; i < 20; i++)
          _txn(
            _day(i % 4, 1 + i % 5, 13, i % 3),
            3800 + (i % 5) * 100,
            payee: 'canteen',
          ),
        _txn(_day(0, 1, 13), 90000, payee: 'canteen'),
      ];
      final c = _only(
        detectPatterns(txns, nowUtc: _now),
        PatternKind.regularPayee,
      );
      expect(c.category, 'food');
      expect(c.status, PatternStatus.suggested);
      expect(c.evidence, 20);
      expect(c.rule!.scope, PayeeScope.onePayee);
      expect(c.rule!.payeeKey, 'canteen');
      expect(c.rule!.startHour, 13);
      expect(c.rule!.endHour, 14);
    });

    test('a regular evening payee asks for a category', () {
      final txns = [
        for (var i = 0; i < 10; i++)
          _txn(
            _day(i % 4, 1 + i % 7 % 5, i.isEven ? 19 : 20),
            30000,
            payee: 'tutor',
          ),
      ];
      final c = _only(
        detectPatterns(txns, nowUtc: _now),
        PatternKind.regularPayee,
      );
      expect(c.category, isNull);
      expect(c.rule!.startHour, 19);
      expect(c.rule!.endHour, 21);
    });

    test('lunchtime but expensive asks for a category', () {
      final txns = [
        for (var i = 0; i < 9; i++)
          _txn(_day(i % 4, 1 + i % 5, 12), 90000, payee: 'big'),
      ];
      expect(
        _only(
          detectPatterns(txns, nowUtc: _now),
          PatternKind.regularPayee,
        ).category,
        isNull,
      );
    });

    test('too few payments, or too spread out, gives nothing', () {
      final few = [
        for (var i = 0; i < 7; i++)
          _txn(_day(i % 4, 1 + i % 5, 13), 4000, payee: 'few'),
      ];
      final spread = [
        for (var i = 0; i < 9; i++)
          _txn(
            _day(i % 4, 1 + i % 5, 13),
            i.isEven ? 1000 : 9000,
            payee: 'spread',
          ),
      ];
      expect(
        detectPatterns([
          ...few,
          ...spread,
        ], nowUtc: _now).where((c) => c.kind == PatternKind.regularPayee),
        isEmpty,
      );
    });

    test('payments with no payee key are not grouped', () {
      final txns = [
        for (var i = 0; i < 10; i++) _txn(_day(i % 4, 1, 13), 4000),
      ];
      expect(
        detectPatterns(
          txns,
          nowUtc: _now,
        ).where((c) => c.kind == PatternKind.regularPayee),
        isEmpty,
      );
    });
  });

  group('recurring', () {
    test('rent-like monthly payments suggest rent', () {
      final txns = [
        for (var m = 8; m <= 11; m++)
          _txn(DateTime(2026, m, 1, 10), 1500000 + m * 100, payee: 'landlord'),
        _txn(DateTime(2026, 10, 15, 10), 4000, payee: 'landlord'),
      ];
      final c = _only(
        detectPatterns(txns, nowUtc: _now),
        PatternKind.recurring,
      );
      expect(c.category, 'rent');
      expect(c.evidence, 4);
      expect(c.rule!.payeeKey, 'landlord');
      expect(c.rule!.weekdays, {1, 2, 3, 4, 5, 6, 7});
      expect(c.rule!.endHour, 24);
    });

    test('small monthly p2p asks, and a merchant is a subscription', () {
      final txns = [
        for (var m = 9; m <= 11; m++)
          _txn(DateTime(2026, m, 3, 9), 50000, payee: 'maid'),
        for (var m = 9; m <= 11; m++)
          _txn(
            DateTime(2026, m, 5, 9),
            19900,
            p2p: false,
            merchantId: 'netflix',
          ),
        for (var m = 9; m <= 10; m++)
          _txn(DateTime(2026, m, 6, 9), 9900, payee: 'twomonths'),
        _txn(DateTime(2026, 11, 7), 100, p2p: false, payee: 'transfer'),
      ];
      final found = detectPatterns(
        txns,
        nowUtc: _now,
      ).where((c) => c.kind == PatternKind.recurring).toList();
      expect(found.map((c) => c.rule!.payeeKey), ['maid', 'netflix']);
      expect(found[0].category, isNull);
      expect(found[1].category, 'subscriptions');
    });
  });

  group('insights', () {
    test('food delivery and quick commerce give insight-only facts', () {
      final txns = [
        for (var i = 0; i < 9; i++)
          _txn(
            DateTime(2026, 11, 2 + i * 3, i < 6 ? 21 : 13),
            40000 + i,
            p2p: false,
            merchantId: i.isEven ? 'swiggy' : 'zomato',
          ),
        for (var i = 0; i < 8; i++)
          _txn(
            DateTime(2026, 11, 2 + i, 20),
            30000,
            p2p: false,
            merchantId: 'blinkit',
          ),
      ];
      final found = detectPatterns(txns, nowUtc: _now);
      final food = _only(found, PatternKind.foodDelivery);
      expect(food.status, PatternStatus.insight);
      expect(food.rule, isNull);
      expect(food.category, isNull);
      expect(food.facts['count'], 9);
      // 23 whole days between first and last order: 9 / (23 / 7) = 2.74.
      expect(food.facts['perWeekX10'], 27);
      expect(food.facts['peakHour'], 21);
      expect(food.facts['medianPaise'], 40004);
      final quick = _only(found, PatternKind.quickCommerce);
      expect(quick.facts['count'], 8);
      expect(quick.facts['perWeekX10'], 80);
      expect(quick.facts['peakHour'], 20);
    });

    test('a short run of orders is not enough', () {
      final txns = [
        for (var i = 0; i < 7; i++)
          _txn(
            DateTime(2026, 11, 2 + i),
            30000,
            p2p: false,
            merchantId: 'zepto',
          ),
      ];
      expect(
        detectPatterns(
          txns,
          nowUtc: _now,
        ).where((c) => c.kind == PatternKind.quickCommerce),
        isEmpty,
      );
    });

    test('day parts split spend by time of day and weekend', () {
      // Mon 2026-11-02 ... Sat 11-07, Sun 11-08.
      final txns = [
        _txn(DateTime(2026, 11, 2, 9), 10000, payee: 'a'),
        _txn(DateTime(2026, 11, 3, 13), 20000, payee: 'b'),
        _txn(DateTime(2026, 11, 4, 18), 30000, payee: 'c'),
        _txn(DateTime(2026, 11, 5, 23), 10000, payee: 'd'),
        _txn(DateTime(2026, 11, 6, 3), 10000, payee: 'e'),
        _txn(DateTime(2026, 11, 7, 10), 10000, payee: 'f'),
        _txn(DateTime(2026, 11, 8, 19), 5000, payee: 'g'),
        _txn(DateTime(2026, 11, 8, 20), 5000, payee: 'h'),
      ];
      final c = _only(detectPatterns(txns, nowUtc: _now), PatternKind.dayParts);
      expect(c.status, PatternStatus.insight);
      expect(c.facts, {
        'count': 8,
        'morningPct': 20,
        'afternoonPct': 20,
        'eveningPct': 40,
        'nightPct': 20,
        'weekendPct': 20,
      });
    });

    test('no day parts for too few or zero-value debits', () {
      final few = [_txn(DateTime(2026, 11, 2, 9), 100)];
      final zero = [
        for (var i = 0; i < 8; i++) _txn(DateTime(2026, 11, 2, 9), 0),
      ];
      for (final txns in [few, zero]) {
        expect(
          detectPatterns(
            txns,
            nowUtc: _now,
          ).where((c) => c.kind == PatternKind.dayParts),
          isEmpty,
        );
      }
    });
  });

  group('ids and rules', () {
    test('pattern ids stay the same when thresholds change slightly', () {
      final txns = _rides(hour: 8, minute: 10, base: 8000);
      final a = _only(detectPatterns(txns, nowUtc: _now), PatternKind.rides);
      final b = _only(
        detectPatterns(
          txns,
          nowUtc: _now,
          policy: const PatternPolicy(minCount: 9, minWeeks: 4),
        ),
        PatternKind.rides,
      );
      expect(a.id, b.id);
      expect(a.id, 'rides:12345:8:1-3:');
      expect(patternId(PatternKind.dayParts, null), 'dayParts::::');
    });

    test('rule round-trips through json', () {
      const rule = PatternRule(
        weekdays: {3, 1},
        startHour: 8,
        endHour: 11,
        minPaise: 100,
        maxPaise: 900,
        scope: PayeeScope.onePayee,
        payeeKey: 'x',
      );
      final json = rule.toJson();
      expect(json['weekdays'], [1, 3]);
      final back = PatternRule.fromJson(json);
      expect(back.weekdays, {1, 3});
      expect(back.scope, PayeeScope.onePayee);
      expect(back.payeeKey, 'x');
      expect(back.maxPaise, 900);
    });

    test('matchesRule respects weekday, hour, band and new-payee scope', () {
      const ride = PatternRule(
        weekdays: {1, 2, 3, 4, 5},
        startHour: 8,
        endHour: 11,
        minPaise: 8000,
        maxPaise: 16000,
        scope: PayeeScope.newPayees,
      );
      final monday = DateTime(2026, 11, 2, 9);
      final counts = {'new': 1, 'old': 5};
      bool ok(PatternTxn t) => matchesRule(ride, t, counts);
      expect(ok(_txn(monday, 10000, payee: 'new')), isTrue);
      expect(ok(_txn(monday, 10000)), isTrue);
      expect(ok(_txn(monday, 10000, payee: 'old')), isFalse);
      expect(ok(_txn(monday, 10000, payee: 'new', p2p: false)), isFalse);
      expect(ok(_txn(DateTime(2026, 11, 7, 9), 10000)), isFalse);
      expect(ok(_txn(DateTime(2026, 11, 2, 7), 10000)), isFalse);
      expect(ok(_txn(DateTime(2026, 11, 2, 11), 10000)), isFalse);
      expect(ok(_txn(monday, 7999)), isFalse);
      expect(ok(_txn(monday, 16001)), isFalse);
      const one = PatternRule(
        weekdays: {1},
        startHour: 0,
        endHour: 24,
        minPaise: 0,
        maxPaise: 99999,
        scope: PayeeScope.onePayee,
        payeeKey: 'tutor',
      );
      expect(matchesRule(one, _txn(monday, 5, payee: 'tutor'), counts), isTrue);
      expect(
        matchesRule(one, _txn(monday, 5, payee: 'other'), counts),
        isFalse,
      );
    });
  });
}
