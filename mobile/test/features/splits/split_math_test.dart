import 'package:fincy/features/splits/split_math.dart';
import 'package:fincy/features/splits/split_plan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an amount field reads back as the amount it was given', () {
    for (final paise in [45, 140, 650, 9950, 124050, 214000]) {
      expect(parsePaise(paiseToField(paise)), paise);
    }
  });

  const ids = ['me', 'a', 'b'];

  group('apportion', () {
    test('hands leftover paise to the earlier index on ties', () {
      expect(apportion(1, [1, 1, 1]), [1, 0, 0]);
    });
    test('zero total or zero weights give zeros', () {
      expect(apportion(0, [1, 2]), [0, 0]);
      expect(apportion(100, [0, 0]), [0, 0]);
    });
    test('largest remainder wins the leftover', () {
      expect(apportion(1000, [1, 2]), [333, 667]);
    });
  });

  group('small amounts (#257)', () {
    test('a share under ₹1 that someone would owe is too small', () {
      for (final plan in const [
        SplitPlan(),
        SplitPlan(type: SplitType.shares, inputs: {'me': 1, 'a': 1, 'b': 1}),
      ]) {
        final calc = computeSplit(total: 200, ids: ids, plan: plan);
        expect(calc.tooSmall, isTrue);
        expect(calc.shares, isNull);
      }
      final kept = computeSplit(
        total: 200,
        ids: ids,
        plan: const SplitPlan(),
        allowSmall: true,
      );
      expect(kept.shares, [67, 67, 66]);
    });
    test('the payer can keep any share, and nobody needs one', () {
      final calc = computeSplit(
        total: 150,
        ids: ids,
        plan: const SplitPlan(
          type: SplitType.exact,
          inputs: {'me': 50, 'a': 100},
        ),
      );
      expect(calc.shares, [50, 100, 0]);
    });
    test('a balance is open from 50 paise, the least that reads ₹1', () {
      expect(
        [
          for (final p in [49, -49, 50, -50]) openPaise(p),
        ],
        [0, 0, 50, -50],
      );
    });
  });

  group('computeSplit equal', () {
    test('first people get the extra paise', () {
      final calc = computeSplit(total: 1000, ids: ids, plan: const SplitPlan());
      expect(calc.shares, [334, 333, 333]);
      expect(calc.unit, SplitUnit.paise);
      expect(calc.left, 0);
      expect(calc.negative, isFalse);
    });
    test('ticked ids get zero', () {
      final calc = computeSplit(
        total: 1000,
        ids: ids,
        plan: const SplitPlan(out: {'b'}),
      );
      expect(calc.shares, [500, 500, 0]);
    });
    test('everyone out leaves the whole total', () {
      final calc = computeSplit(
        total: 1000,
        ids: ids,
        plan: const SplitPlan(out: {'me', 'a', 'b'}),
      );
      expect(calc.shares, isNull);
      expect(calc.left, 1000);
    });
  });

  group('computeSplit exact', () {
    SplitCalc exact(Map<String, int> inputs) => computeSplit(
      total: 1000,
      ids: const ['me', 'a'],
      plan: SplitPlan(type: SplitType.exact, inputs: inputs),
    );
    test('adds up', () {
      expect(exact({'me': 300, 'a': 700}).shares, [300, 700]);
    });
    test('under', () {
      final calc = exact({'me': 300, 'a': 600});
      expect(calc.shares, isNull);
      expect(calc.left, 100);
      expect(calc.unit, SplitUnit.paise);
    });
    test('over', () {
      expect(exact({'me': 300, 'a': 800}).left, -100);
    });
    test('missing key counts as zero', () {
      expect(exact({'me': 1000}).shares, [1000, 0]);
    });
  });

  group('computeSplit percent', () {
    test('adds up to 10000 bp', () {
      final calc = computeSplit(
        total: 1000,
        ids: ids,
        plan: const SplitPlan(
          type: SplitType.percent,
          inputs: {'me': 3333, 'a': 3333, 'b': 3334},
        ),
      );
      expect(calc.shares, [333, 333, 334]);
      expect(calc.unit, SplitUnit.basisPoints);
    });
    test('under reports basis points left', () {
      final calc = computeSplit(
        total: 100,
        ids: const ['me', 'a'],
        plan: const SplitPlan(
          type: SplitType.percent,
          inputs: {'me': 5000, 'a': 4000},
        ),
      );
      expect(calc.shares, isNull);
      expect(calc.left, 1000);
      expect(calc.unit, SplitUnit.basisPoints);
    });
  });

  group('computeSplit shares', () {
    test('weights apportion the total', () {
      final calc = computeSplit(
        total: 1000,
        ids: const ['me', 'a'],
        plan: const SplitPlan(
          type: SplitType.shares,
          inputs: {'me': 1, 'a': 2},
        ),
      );
      expect(calc.shares, [333, 667]);
      expect(calc.unit, SplitUnit.none);
      expect(calc.left, 0);
    });
    test('all zero weights give no shares', () {
      final calc = computeSplit(
        total: 1000,
        ids: const ['me', 'a'],
        plan: const SplitPlan(type: SplitType.shares),
      );
      expect(calc.shares, isNull);
      expect(calc.unit, SplitUnit.none);
    });
  });

  group('computeSplit adjust', () {
    test('adjustment on top of an equal base', () {
      final calc = computeSplit(
        total: 1000,
        ids: const ['me', 'a'],
        plan: const SplitPlan(type: SplitType.adjust, inputs: {'a': 200}),
      );
      expect(calc.shares, [400, 600]);
      expect(calc.unit, SplitUnit.paise);
    });
    test('negative share is flagged', () {
      final calc = computeSplit(
        total: 1000,
        ids: const ['me', 'a'],
        plan: const SplitPlan(type: SplitType.adjust, inputs: {'a': -1700}),
      );
      expect(calc.negative, isTrue);
      expect(calc.shares, isNull);
    });
    test('adjustments above the total are flagged', () {
      final calc = computeSplit(
        total: 1000,
        ids: const ['me', 'a'],
        plan: const SplitPlan(type: SplitType.adjust, inputs: {'a': 1500}),
      );
      expect(calc.negative, isTrue);
      expect(calc.shares, isNull);
    });
  });

  group('SplitPlan.copyWith', () {
    test('replaces given fields and keeps the rest', () {
      const plan = SplitPlan(out: {'a'}, inputs: {'me': 1});
      final copy = plan.copyWith(
        type: SplitType.shares,
        payerId: 'a',
        out: {'b'},
        inputs: {'a': 2},
      );
      expect(copy.type, SplitType.shares);
      expect(copy.payerId, 'a');
      expect(copy.out, {'b'});
      expect(copy.inputs, {'a': 2});
      final same = plan.copyWith();
      expect(same.type, SplitType.equal);
      expect(same.payerId, 'me');
      expect(same.out, {'a'});
      expect(same.inputs, {'me': 1});
    });
  });
}
