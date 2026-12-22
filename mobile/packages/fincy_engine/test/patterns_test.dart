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
  payeeName: payee == null ? null : 'Name of $payee',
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
      // Payments run 08:10 to 09:40, so the hours are 8 up to 10.
      expect(c.rule!.startHour, 8);
      expect(c.rule!.endHour, 10);
      expect(c.rule!.scope, PayeeScope.newPayees);
      // The band is exactly the cluster's lowest and highest payment.
      expect(c.rule!.minPaise, 8000);
      expect(c.rule!.maxPaise, 19000);
      expect(c.facts['count'], 12);
      expect(c.facts['medianPaise'], 13500);
      expect(c.id, patternId(PatternKind.rides, c.rule));
    });

    test('a different user with evening rides gets an evening window', () {
      final txns = _rides(hour: 18, minute: 0, base: 20000);
      final c = _only(detectPatterns(txns, nowUtc: _now), PatternKind.rides);
      expect(c.rule!.startHour, 18);
      expect(c.rule!.endHour, 20);
      expect(c.rule!.minPaise, 20000);
      expect(c.rule!.maxPaise, 31000);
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

    test('a driver seen again later still counts while new', () {
      final txns = [
        ..._rides(hour: 8, minute: 10, base: 8000),
        for (var i = 0; i < 3; i++)
          _txn(_day(1, 1 + i, 9), 9000, payee: 'same'),
      ];
      final c = _only(detectPatterns(txns, nowUtc: _now), PatternKind.rides);
      expect(c.facts['count'], 14);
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

    test('days in one ISO week across New Year count as one week', () {
      // 2025-12-29 (Mon) and 2026-01-01 (Thu) are both in ISO 2026-W01.
      final txns = [
        for (final (d, n) in [
          (DateTime(2025, 12, 22), 3),
          (DateTime(2025, 12, 29), 2),
          (DateTime(2026, 1, 1), 2),
          (DateTime(2026, 1, 5), 3),
        ])
          for (var i = 0; i < n; i++)
            _txn(
              d.add(Duration(hours: 8, minutes: i)),
              9000,
              payee: 'y$i${d.day}',
            ),
      ];
      final now = DateTime.utc(2026, 2, 1);
      bool rides(PatternPolicy p) => detectPatterns(
        txns,
        nowUtc: now,
        policy: p,
      ).any((c) => c.kind == PatternKind.rides);
      expect(rides(const PatternPolicy()), isTrue);
      expect(rides(const PatternPolicy(minWeeks: 4)), isFalse);
    });

    test('scattered one-off daytime payments are not rides', () {
      var seed = 7;
      int next(int n) {
        seed = (seed * 1103515245 + 12345) & 0x7fffffff;
        return (seed >> 8) % n;
      }

      final txns = [
        for (var i = 0; i < 300; i++)
          _txn(
            DateTime(2026, 6, 8 + next(180), 6 + next(17), next(60)),
            1000 + next(299000),
            payee: 'once$i',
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

    test('big one-off payments in the window stay out of the band', () {
      final txns = [
        ..._rides(hour: 8, minute: 10, base: 8000),
        _txn(_day(0, 1, 9), 1342800, payee: 'big1'),
        _txn(_day(1, 2, 9), 500000, payee: 'big2'),
        _txn(_day(2, 3, 9), 90000, payee: 'big3'),
      ];
      final c = _only(detectPatterns(txns, nowUtc: _now), PatternKind.rides);
      expect(c.rule!.minPaise, 8000);
      expect(c.rule!.maxPaise, 19000);
      expect(c.facts['count'], 12);
      expect(c.facts['maxPaise'], 19000);
    });

    test('a cluster too thin inside a busy window is not a ride', () {
      // 8 payments of Rs 100 among 40 spread-out payments in the same window.
      final txns = [
        for (var i = 0; i < 8; i++)
          _txn(_day(i % 4, 1 + i % 5, 8, i), 10000, payee: 'c$i'),
        for (var i = 0; i < 40; i++)
          _txn(
            _day(i % 4, 1 + i % 5, 6 + i % 17, 30),
            1000 + i * 40000,
            payee: 's$i',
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

    test('an extra in-window payment keeps the same id', () {
      final txns = _rides(hour: 8, minute: 10, base: 8000);
      final more = [...txns, _txn(_day(1, 3, 9, 30), 12500, payee: 'extra')];
      expect(
        _only(detectPatterns(more, nowUtc: _now), PatternKind.rides).id,
        _only(detectPatterns(txns, nowUtc: _now), PatternKind.rides).id,
      );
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
      // The display name rides along, and survives the stored JSON.
      expect(c.rule!.payeeName, 'Name of canteen');
      expect(
        PatternRule.fromJson(c.rule!.toJson()).payeeName,
        'Name of canteen',
      );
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

    test('eight payments on one day are not a regular payee', () {
      final txns = [
        for (var i = 0; i < 8; i++)
          _txn(_day(0, 2, 13, i), 4000, payee: 'once'),
      ];
      expect(
        detectPatterns(
          txns,
          nowUtc: _now,
        ).where((c) => c.kind == PatternKind.regularPayee),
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

    test('small monthly p2p asks, and a merchant is never suggested', () {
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
      // The merchant's category comes from the merchant, so a pattern on it
      // would change nothing.
      expect(found.map((c) => c.rule!.payeeKey), ['maid']);
      expect(found.single.rule!.payeeName, 'Name of maid');
      expect(found.single.category, isNull);
    });
  });

  group('recurring dedupe', () {
    test('a regular payee is not also recurring', () {
      final txns = [
        for (var m = 7; m <= 11; m++)
          for (final d in [3, 17])
            _txn(DateTime(2026, m, d, 13), 4000, payee: 'lunch'),
      ];
      final found = detectPatterns(txns, nowUtc: _now);
      expect(
        found.where((c) => c.kind == PatternKind.regularPayee),
        hasLength(1),
      );
      expect(found.where((c) => c.kind == PatternKind.recurring), isEmpty);
    });

    test('frequent payees are not subscriptions', () {
      final txns = [
        for (var m = 9; m <= 11; m++)
          for (var d = 1; d <= 3; d++)
            _txn(
              DateTime(2026, m, d, 20),
              30000,
              p2p: false,
              merchantId: 'swiggy',
            ),
      ];
      expect(
        detectPatterns(
          txns,
          nowUtc: _now,
        ).where((c) => c.kind == PatternKind.recurring),
        isEmpty,
      );
    });
  });

  group('rule kinds', () {
    test('no rule kind matches a merchant payment', () {
      const rule = PatternRule(
        weekdays: {1, 2, 3, 4, 5, 6, 7},
        startHour: 0,
        endHour: 24,
        minPaise: 0,
        maxPaise: 99999999,
        scope: PayeeScope.onePayee,
        payeeKey: 'netflix',
      );
      final t = _txn(
        DateTime(2026, 11, 5, 9),
        19900,
        p2p: false,
        merchantId: 'netflix',
      );
      bool match(PatternKind kind) => matchesRule(kind, rule, t, const {});
      expect(match(PatternKind.recurring), isFalse);
      expect(match(PatternKind.rides), isFalse);
      expect(match(PatternKind.regularPayee), isFalse);
      expect(match(PatternKind.foodDelivery), isFalse);
      expect(match(PatternKind.quickCommerce), isFalse);
      expect(match(PatternKind.dayParts), isFalse);
    });
  });

  group('edges', () {
    test('nothing in, nothing out, even with zero floors', () {
      expect(
        detectPatterns(
          const [],
          nowUtc: _now,
          policy: const PatternPolicy(minCount: 0, regularMinCount: 0),
        ),
        isEmpty,
      );
    });

    test('the 183-day cutoff keeps the edge and drops one minute before', () {
      // now is 2026-12-07 11:30 IST; 183 days earlier is 2026-06-07 11:30.
      List<PatternCandidate> run(DateTime at) => detectPatterns(
        [_txn(at, 100, payee: 'a')],
        nowUtc: _now,
        policy: const PatternPolicy(minCount: 1),
      );
      expect(run(DateTime(2026, 6, 7, 11, 30)), hasLength(1));
      expect(run(DateTime(2026, 6, 7, 11, 29)), isEmpty);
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

  group('txn ids (#130)', () {
    test('every kind lists exactly the payments it counted', () {
      final rides = _rides(hour: 8, minute: 10, base: 8000);
      final canteen = [
        for (var i = 0; i < 20; i++)
          _txn(
            _day(i % 4, 1 + i % 5, 13, i % 3),
            3800 + (i % 5) * 100,
            payee: 'canteen',
          ),
      ];
      // One payment far from the median is not counted, so not listed.
      final outlier = _txn(_day(0, 1, 13), 90000, payee: 'canteen');
      final rent = [
        for (var m = 8; m <= 11; m++)
          _txn(DateTime(2026, m, 1, 10), 1500000 + m * 100, payee: 'landlord'),
      ];
      final swiggy = [
        for (var i = 0; i < 9; i++)
          _txn(
            DateTime(2026, 11, 2 + i * 3, 21),
            40000,
            p2p: false,
            merchantId: 'swiggy',
          ),
      ];
      final zepto = [
        for (var i = 0; i < 8; i++)
          _txn(
            DateTime(2026, 11, 2 + i, 20),
            30000,
            p2p: false,
            merchantId: 'zepto',
          ),
      ];
      final all = [...rides, ...canteen, outlier, ...rent, ...swiggy, ...zepto];
      final found = detectPatterns(all, nowUtc: _now);
      for (final kind in PatternKind.values) {
        final c = _only(found, kind);
        expect(c.txnIds.length, c.facts['count'], reason: kind.name);
        expect(c.txnIds.toSet().length, c.txnIds.length, reason: kind.name);
      }
      Set<int> ids(List<PatternTxn> l) => {for (final t in l) t.id};
      expect(_only(found, PatternKind.rides).txnIds.toSet(), ids(rides));
      final regular = _only(found, PatternKind.regularPayee).txnIds;
      expect(regular.toSet(), ids(canteen));
      expect(regular, isNot(contains(outlier.id)));
      expect(_only(found, PatternKind.recurring).txnIds.toSet(), ids(rent));
      expect(
        _only(found, PatternKind.foodDelivery).txnIds.toSet(),
        ids(swiggy),
      );
      expect(
        _only(found, PatternKind.quickCommerce).txnIds.toSet(),
        ids(zepto),
      );
      // Day parts count every debit in the window.
      expect(_only(found, PatternKind.dayParts).txnIds.toSet(), ids(all));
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
      bool ok(PatternTxn t) => matchesRule(PatternKind.rides, ride, t, counts);
      expect(ok(_txn(monday, 10000, payee: 'new')), isTrue);
      expect(ok(_txn(monday, 10000)), isTrue);
      expect(ok(_txn(monday, 10000, payee: 'old')), isFalse);
      expect(
        matchesRule(
          PatternKind.rides,
          ride,
          _txn(monday, 10000, payee: 'old'),
          counts,
          newPayeeMaxSeen: 5,
        ),
        isTrue,
      );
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
      expect(
        matchesRule(
          PatternKind.regularPayee,
          one,
          _txn(monday, 5, payee: 'tutor'),
          counts,
        ),
        isTrue,
      );
      expect(
        matchesRule(
          PatternKind.regularPayee,
          one,
          _txn(monday, 5, payee: 'other'),
          counts,
        ),
        isFalse,
      );
    });
  });
}
