import 'dart:math' as math;

import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/app/theme/home_tokens.dart';
import 'package:fincy/features/insights/breakdown.dart';
import 'package:fincy/features/insights/category_breakdown.dart';
import 'package:fincy/features/insights/pie_pack.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/colour_canvas.dart';
import '../support/pump_fincy.dart';

/// A month of ₹42,380: shares 28, 24, 18, 11, 3 and 16 (Other) percent.
const _slices = [
  Slice(
    key: 'food',
    categories: {'food'},
    amount: Paise(1186600),
    previous: Paise(1059500),
  ),
  Slice(
    key: 'rent',
    categories: {'rent'},
    amount: Paise(1017100),
    previous: Paise(1017100),
  ),
  Slice(
    key: 'shopping',
    categories: {'shopping'},
    amount: Paise(762800),
    previous: Paise(829100),
  ),
  Slice(
    key: 'travel',
    categories: {'travel'},
    amount: Paise(466200),
    previous: Paise(355800),
  ),
  Slice(key: 'groceries', categories: {'groceries'}, amount: Paise(145300)),
  Slice(
    key: '',
    categories: {'fuel', 'bills', 'other'},
    amount: Paise(660000),
    previous: Paise(1),
    isOther: true,
  ),
];

Future<void> _pump(
  WidgetTester tester, {
  List<Slice> slices = _slices,
  bool dark = true,
  bool reduced = false,
  bool settle = true,
  Size size = const Size(360, 780),
}) => pumpFincy(
  tester,
  Scaffold(
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: CategoryBreakdown(
        title: 'Spent in December',
        slices: slices,
        spent: true,
        month: 'December',
        lastMonth: 'November',
        lastMonthShort: 'Nov',
      ),
    ),
  ),
  dark: dark,
  size: size,
  disableAnimations: reduced,
  settle: settle,
);

/// Paints the dot rings onto a recording canvas.
ColourCanvas _rings(WidgetTester tester) {
  final paint = tester.widget<CustomPaint>(
    find.byKey(const ValueKey('pie-rings')),
  );
  final canvas = ColourCanvas();
  paint.painter!.paint(canvas, tester.getSize(find.byType(CustomPaint).first));
  return canvas;
}

int _count(ColourCanvas canvas, Color colour) =>
    canvas.circles.where((c) => argb(c.colour) == argb(colour)).length;

Finder _inDetail(String text) => find.descendant(
  of: find.byKey(const ValueKey('pie-detail')),
  matching: find.text(text),
);

/// Clear space between two pies' outermost dots: centre distance less both
/// radii and both rings.
double _clear(Pie a, Pie b, double scale) {
  final reach = (InsightsTokens.pieRingOuter + InsightsTokens.pieDot) * scale;
  return (a.centre - b.centre).distance - a.radius - b.radius - 2 * reach;
}

void _expectClear(PieLayout layout) {
  final pies = layout.pies;
  for (var i = 0; i < pies.length; i++) {
    for (var j = i + 1; j < pies.length; j++) {
      expect(
        _clear(pies[i], pies[j], layout.scale),
        greaterThanOrEqualTo(_minClear),
        reason: 'the rings of pies $i and $j come too close',
      );
    }
  }
}

/// The owner's floor for the space between two pies' rings, in dp.
const _minClear = 8.0;

/// A month of [n] slices, largest first, summing to 1.
List<double> _month(int n) {
  final raw = [for (var i = 0; i < n; i++) 1.0 / (i + 1)];
  final sum = raw.reduce((a, b) => a + b);
  return [for (final r in raw) r / sum];
}

void main() {
  group('packing', () {
    const sets = [
      [.28, .24, .18, .11, .09, .10],
      [1.0],
      [.5, .5],
      [.95, .01, .01, .01, .01, .01],
      [.2, .2, .2, .2, .1, .1],
    ];

    for (final width in [248.0, 288.0, 318.0]) {
      for (final shares in sets) {
        test('$shares at $width: apart, ordered by share, inside the box', () {
          final layout = packPies(shares, width);
          final unit = layout.scale;
          expect(layout.pies, hasLength(shares.length));
          _expectClear(layout);
          // A bigger share never gets a smaller pie.
          for (var i = 0; i < shares.length; i++) {
            for (var j = 0; j < shares.length; j++) {
              if (shares[i] > shares[j]) {
                expect(
                  layout.pies[i].radius,
                  greaterThanOrEqualTo(layout.pies[j].radius),
                );
              }
            }
          }
          // The rings stay in the box, and the cluster is centred in it.
          final reach =
              (InsightsTokens.pieRingOuter + InsightsTokens.pieDot) * unit;
          final box = layout.pies
              .map((p) => Rect.fromCircle(center: p.centre, radius: p.radius))
              .reduce((a, b) => a.expandToInclude(b))
              .inflate(reach);
          expect(box.left, greaterThanOrEqualTo(-.01));
          expect(box.right, lessThanOrEqualTo(width + .01));
          expect(box.top, greaterThanOrEqualTo(-.01));
          expect(box.bottom, lessThanOrEqualTo(layout.size.height + .01));
          expect(box.center.dx, moreOrLessEquals(width / 2, epsilon: .01));
          expect(layout.size.width, width);
        });
      }
    }

    test('the same shares give the same layout', () {
      final a = packPies(sets.first, 288);
      final b = packPies(sets.first, 288);
      expect(
        [for (final p in a.pies) p.centre],
        [for (final p in b.pies) p.centre],
      );
    });

    test('the prototype width draws at scale 1; wider cards do not grow', () {
      final design = packPies(sets.first, InsightsTokens.pieDesignWidth);
      expect(design.scale, 1);
      expect(design.size.height, InsightsTokens.pieDesignHeight);
      final wide = packPies(sets.first, 600);
      expect(wide.scale, 1);
      expect(wide.pies.first.radius, design.pies.first.radius);
      expect(packPies(sets.first, 159).scale, lessThanOrEqualTo(.5));
    });

    test('a lone pie keeps its full share-based size', () {
      expect(
        packPies([1.0], InsightsTokens.pieDesignWidth).pies.single.radius,
        InsightsTokens.pieRadiusPerRoot,
      );
    });

    // The owner's rules (2026-12-07): no two dots touch, within a row or
    // across the two rows, and no two pies' rings come within 8 dp, for one
    // to six slices on 320 and 360 dp phones (cards 248 and 288 wide) and at
    // those widths themselves.
    for (final width in [248.0, 288.0, 320.0, 360.0]) {
      for (var n = 1; n <= 6; n++) {
        test('$n slices at $width: dots and rings keep apart', () {
          final shares = _month(n);
          final layout = packPies(shares, width);
          _expectClear(layout);
          final dot = InsightsTokens.pieDot * layout.scale;
          // A dot diameter plus a half-diameter gap.
          final apart = 2 * dot * InsightsTokens.pieDotSpacing;
          for (var i = 0; i < n; i++) {
            final dots = [
              for (final row in pieRings(
                layout.pies[i],
                shares[i],
                layout.scale,
              ))
                ...row.dots,
            ];
            var nearest = double.infinity;
            for (var a = 0; a < dots.length; a++) {
              for (var b = a + 1; b < dots.length; b++) {
                nearest = math.min(nearest, (dots[a] - dots[b]).distance);
              }
            }
            expect(nearest, greaterThanOrEqualTo(apart - 1e-9));
            expect(nearest, greaterThanOrEqualTo(2 * dot));
          }
          // Every dot stays inside the chart, and fits its width.
          for (var i = 0; i < n; i++) {
            for (final row in pieRings(
              layout.pies[i],
              shares[i],
              layout.scale,
            )) {
              for (final d in row.dots) {
                expect(d.dx - dot, greaterThanOrEqualTo(-1e-6));
                expect(d.dx + dot, lessThanOrEqualTo(width + 1e-6));
                expect(d.dy - dot, greaterThanOrEqualTo(-1e-6));
                expect(
                  d.dy + dot,
                  lessThanOrEqualTo(layout.size.height + 1e-6),
                );
              }
            }
          }
        });
      }
    }

    test('small pies keep the minimum radius', () {
      final layout = packPies(sets[3], 318);
      for (final pie in layout.pies.skip(1)) {
        expect(pie.radius, InsightsTokens.pieMinRadius * layout.scale);
      }
    });

    test('pies that cannot fit grow the box taller instead of overlapping', () {
      // More pies than any month shows, so even the smallest cannot fit.
      final shares = List.filled(60, 1 / 60);
      const width = 120.0;
      final layout = packPies(shares, width);
      final unit = width / InsightsTokens.pieDesignWidth;
      expect(
        layout.size.height,
        greaterThan(InsightsTokens.pieDesignHeight * unit),
      );
      expect(layout.scale, lessThan(unit));
      _expectClear(layout);
    });
  });

  group('ring dots', () {
    const pie = (centre: Offset(100, 100), radius: 40.0);

    test('two rows, as many dots as fit, lit clockwise to the share', () {
      final rows = pieRings(pie, .25, 1);
      expect(rows, hasLength(2));
      final spacing = 2 * InsightsTokens.pieDot * InsightsTokens.pieDotSpacing;
      for (final (k, row) in rows.indexed) {
        final r =
            40 +
            (k == 0
                ? InsightsTokens.pieRingInner
                : InsightsTokens.pieRingOuter);
        // One more dot would bring two neighbours closer than the spacing.
        final more = row.dots.length + 1;
        expect(2 * r * math.sin(math.pi / more), lessThan(spacing));
        expect(row.lit, (row.dots.length * .25).round());
        // The first dot is at 12 o'clock, the next one clockwise of it.
        expect(row.dots.first.dx, closeTo(100, 1e-9));
        expect(row.dots.first.dy, closeTo(100 - r, 1e-9));
        expect(row.dots[1].dx, greaterThan(100));
      }
      // Half the scale on a pie half the size: the same dots.
      const half = (centre: Offset(100, 100), radius: 20.0);
      expect(pieRings(half, .25, .5).first.dots.length, rows.first.dots.length);
    });

    test('a tiny share lights one dot, none lights none, all lights all', () {
      expect(pieRings(pie, .0001, 1).first.lit, 1);
      expect(pieRings(pie, 0, 1).first.lit, 0);
      final full = pieRings(pie, 1, 1).first;
      expect(full.lit, full.dots.length);
    });
  });

  group('the cluster', () {
    testWidgets('one pie per slice, the largest lit teal, others in ink', (
      tester,
    ) async {
      await _pump(tester);
      for (var i = 0; i < _slices.length; i++) {
        expect(find.byKey(ValueKey('pie-$i')), findsOneWidget);
      }
      expect(find.text('8 categories'), findsOneWidget);
      expect(find.text('₹42,380'), findsOneWidget);

      final colors = FincyColors.dark;
      final canvas = _rings(tester);
      final box = tester.getSize(find.byKey(const ValueKey('pie-rings')));
      final shares = [for (final s in _slices) s.amount.value / 4238000];
      final layout = packPies(shares, box.width);
      List<DotRow> rings(int i) =>
          pieRings(layout.pies[i], shares[i], layout.scale);
      int lit(int i) => rings(i).fold(0, (sum, row) => sum + row.lit);
      final total = [
        for (var i = 0; i < _slices.length; i++)
          for (final row in rings(i)) row.dots.length,
      ].reduce((a, b) => a + b);
      final ink = [for (var i = 1; i < _slices.length; i++) lit(i)];
      expect(_count(canvas, colors.accent), lit(0));
      expect(_count(canvas, colors.text), ink.reduce((a, b) => a + b));
      expect(canvas.circles, hasLength(total));
      expect(
        _count(canvas, colors.dmOff),
        total - lit(0) - ink.reduce((a, b) => a + b),
      );
    });

    testWidgets('the light theme lights dots in its own ink and teal', (
      tester,
    ) async {
      await _pump(tester, dark: false);
      final canvas = _rings(tester);
      expect(_count(canvas, FincyColors.light.accent), greaterThan(0));
      expect(_count(canvas, FincyColors.light.text), greaterThan(0));
      expect(_count(canvas, FincyColors.light.dmOff), greaterThan(0));
    });

    testWidgets('the rings sweep in, or stand still with reduced motion', (
      tester,
    ) async {
      await _pump(tester, settle: false);
      expect(_count(_rings(tester), FincyColors.dark.accent), 0);
      await tester.pumpAndSettle();
      expect(_count(_rings(tester), FincyColors.dark.accent), greaterThan(0));

      await _pump(tester, reduced: true, settle: false);
      // A fresh tree: keyed differently so the state is new.
      expect(_count(_rings(tester), FincyColors.dark.accent), greaterThan(0));
    });

    testWidgets('tapping a pie selects it and fills the detail row', (
      tester,
    ) async {
      await _pump(tester);
      expect(_inDetail('Food'), findsOneWidget);
      expect(_inDetail('28% of December'), findsOneWidget);
      expect(_inDetail('₹11,866'), findsOneWidget);
      expect(_inDetail('12% vs same days of Nov'), findsOneWidget);
      final accentBefore = _count(_rings(tester), FincyColors.dark.accent);

      await tester.tap(find.byKey(const ValueKey('pie-2')));
      await tester.pumpAndSettle();
      expect(_inDetail('Shopping'), findsOneWidget);
      expect(_inDetail('18% of December'), findsOneWidget);
      expect(_inDetail('₹7,628'), findsOneWidget);
      expect(_inDetail('8% vs same days of Nov'), findsOneWidget);
      expect(
        _count(_rings(tester), FincyColors.dark.accent),
        isNot(accentBefore),
      );

      // Tapping the selected pie again changes nothing.
      await tester.tap(find.byKey(const ValueKey('pie-2')));
      await tester.pumpAndSettle();
      expect(_inDetail('Shopping'), findsOneWidget);
    });

    testWidgets('each pie is a button read as name, share and amount', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester);
      expect(
        find.bySemanticsLabel('Groceries, 3 percent, ₹1,453'),
        findsOneWidget,
      );
      final food = tester.getSemantics(find.byKey(const ValueKey('pie-0')));
      expect(food.label, 'Food, 28 percent, ₹11,866');
      expect(food.flagsCollection.isButton, isTrue);
      expect(food.flagsCollection.isSelected.name, 'isTrue');
      expect(find.bySemanticsLabel('Spending by category'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('change on last month: up, down, same, none', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester);
      Future<void> pick(int i) async {
        await tester.tap(find.byKey(ValueKey('pie-$i')));
        await tester.pumpAndSettle();
      }

      expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          RegExp('Up 12 percent on the same days of November'),
        ),
        findsOneWidget,
      );
      await pick(1);
      expect(_inDetail('0% vs same days of Nov'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_forward_rounded), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('Level with the same days of November')),
        findsOneWidget,
      );
      await pick(2);
      expect(find.byIcon(Icons.arrow_downward_rounded), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          RegExp('Down 8 percent on the same days of November'),
        ),
        findsOneWidget,
      );
      await pick(4);
      expect(_inDetail('Nothing in the same days of Nov'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('Nothing in the same days of Nov')),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('Other has its own pie and icon', (tester) async {
      await _pump(tester);
      await tester.tap(find.byKey(const ValueKey('pie-5')));
      await tester.pumpAndSettle();
      expect(_inDetail('Other'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('pie-detail')),
          matching: find.byIcon(Icons.more_horiz_rounded),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a share under 1% reads as 1%', (tester) async {
      await _pump(
        tester,
        slices: const [
          Slice(key: 'rent', amount: Paise(100000)),
          Slice(key: 'food', amount: Paise(100)),
        ],
      );
      expect(find.text('1%'), findsOneWidget);
    });

    for (final dark in [true, false]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('320 x 568 at text scale $scale, dark $dark: no overflow', (
          tester,
        ) async {
          tester.view
            ..physicalSize = smallPhone * 2
            ..devicePixelRatio = 2;
          addTearDown(tester.view.reset);
          await pumpFincy(
            tester,
            const Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(20),
                child: CategoryBreakdown(
                  title: 'Spent in December',
                  slices: _slices,
                  spent: true,
                  month: 'December',
                  lastMonth: 'November',
                  lastMonthShort: 'Nov',
                ),
              ),
            ),
            dark: dark,
            textScale: scale,
            size: smallPhone,
          );
          expect(tester.takeException(), isNull);
          // Every pie stays inside the card.
          final card = tester.getRect(find.byType(CategoryBreakdown));
          for (var i = 0; i < _slices.length; i++) {
            final pie = tester.getRect(find.byKey(ValueKey('pie-$i')));
            expect(card.contains(pie.topLeft), isTrue);
            expect(card.contains(pie.bottomRight), isTrue);
          }
        });
      }
    }
  });
}
