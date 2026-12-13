// Pins the fixes from the dark real-device tour (2026-12-07) of the profile
// and settings screens.
import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/features/profile/profile_frame.dart';
import 'package:fincy/features/profile/profile_strips.dart';
import 'package:fincy/widgets/fincy_scaffold.dart';
import 'package:fincy/widgets/fincy_card.dart';
import 'package:fincy/widgets/line_chart.dart';
import 'package:fincy/widgets/rings.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';
import '../../support/fake_api.dart';
import '../../support/profile_harness.dart';
import '../../support/shell_harness.dart';

const _size = Size(360, 780);

final _failingLedger = ledgerProvider.overrideWith(
  (ref) => Stream<List<LedgerEntry>>.error(StateError('tour')),
);

Future<ProfileRig> _open(
  WidgetTester tester,
  String location, {
  List<Override> overrides = const [],
  bool budget = false,
  FakeApi? api,
}) async {
  final rig = ProfileRig(api ?? FakeApi());
  rig.user['phone'] = '+919876543210';
  final engine = await openEngine(tester);
  if (budget) {
    await tester.runAsync(() => engine.setBudget(monthlyPaise: 5000000));
  }
  await rig.pump(
    tester,
    engine,
    location: location,
    size: _size,
    overrides: [
      entitlementProvider.overrideWithValue(const Entitlement(premium: true)),
      ...overrides,
    ],
  );
  return rig;
}

FincyColors _colors(WidgetTester tester) =>
    tester.element(find.byType(FincyScaffold).first).fincyColors;

void main() {
  test('phone numbers are grouped as people write them', () {
    expect(displayPhone('+919876543210'), '+91 98765 43210');
    expect(displayPhone('+91 ••••• •3210'), '+91 ••••• •3210');
    expect(displayPhone('+14155550100'), '+14155550100');
  });

  group('profile', () {
    shellTest(
      'strip hints sit at the right edge; the spend line fills the card; '
      'milestone tiles share one height',
      (tester) async {
        await _open(
          tester,
          '/profile',
          budget: true,
          overrides: [
            ledgerOf([
              for (var i = 0; i < 120; i++)
                entry(
                  id: i + 1,
                  at: DateTime.utc(2026, 12, 8).subtract(Duration(days: i)),
                ),
            ]),
          ],
        );
        expect(find.text('+91 98765 43210'), findsOneWidget);

        final right = _size.width - Space.screen - Space.s8;
        await see(tester, find.text('Spend vs budget'));
        expect(
          tester.getRect(find.text('Spend vs budget')).right,
          moreOrLessEquals(right, epsilon: 1),
        );
        await see(tester, find.byType(YearStrip));
        final strip = tester.getRect(find.byType(YearStrip));
        final line = tester.getRect(find.byType(FincyLineChart));
        expect(line.width, greaterThan(strip.width * 0.8));

        await see(tester, find.textContaining(' of 5'));
        expect(
          tester.getRect(find.textContaining(' of 5')).right,
          moreOrLessEquals(right, epsilon: 1),
        );
        await see(tester, find.byType(MilestoneStrip));
        final tiles = find.descendant(
          of: find.byType(MilestoneStrip),
          // The tiles, not the round badges inside them.
          matching: find.byWidgetPredicate(
            (w) => w is FincyCard && w.radius == Radii.card,
          ),
        );
        final heights = {
          for (final e in tiles.evaluate())
            tester.getSize(find.byWidget(e.widget)).height,
        };
        expect(heights, hasLength(1));
      },
    );

    shellTest('edit: with the keyboard up the hero gives way to the fields', (
      tester,
    ) async {
      await _open(tester, '/profile/edit');
      expect(find.byType(Rings), findsOneWidget);
      await tester.showKeyboard(find.byType(TextField).first);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(find.byType(Rings), findsNothing);
      final email = tester.getRect(find.byType(TextField).last);
      final save = tester.getRect(find.text('Save'));
      expect(email.bottom, lessThan(save.top));
      expect(tester.testTextInput.isVisible, isTrue, reason: 'focus is kept');
    });
  });

  group('settings', () {
    shellTest('phone grouped, chosen theme lit, switch rows wrap', (
      tester,
    ) async {
      await _open(tester, '/settings');
      expect(find.text('+91 98765 43210'), findsOneWidget);

      // The chosen theme is the selected lit pill (#80), its label in text.
      final colors = _colors(tester);
      final pill = tester.getRect(find.byKey(const ValueKey('theme-pill')));
      expect(pill.overlaps(tester.getRect(find.text('System'))), isTrue);
      expect(
        tester
            .widget<FincyCard>(
              find.descendant(
                of: find.byKey(const ValueKey('theme-pill')),
                matching: find.byType(FincyCard),
              ),
            )
            .selected,
        isTrue,
      );
      Color? colourOf(String label) => tester
          .widget<DefaultTextStyle>(
            find
                .ancestor(
                  of: find.text(label),
                  matching: find.byType(DefaultTextStyle),
                )
                .first,
          )
          .style
          .color;
      expect(colourOf('System'), colors.text);
      expect(colourOf('Dark'), colors.text2);

      final sub = tester.widget<Text>(
        find.text('Shows ₹ •••• until you tap the total'),
      );
      expect(sub.maxLines, isNull);
      expect(sub.overflow, isNull);

      // The whole row flips the switch.
      await tester.tap(find.text('Hide amounts on Home'));
      await settleReal(tester);
      final toggle = find.descendant(
        of: find.widgetWithText(SwitchRow, 'Hide amounts on Home'),
        matching: find.byType(Switch),
      );
      expect(tester.widget<Switch>(toggle).value, isTrue);
    });

    shellTest('profile failed to load: the hero says so and retries', (
      tester,
    ) async {
      final api = FakeApi();
      var fail = true;
      final rig = ProfileRig(api);
      api.on(
        'GET',
        '/v1/me',
        (_) => fail
            ? const FakeReply(500, {'error': 'x'})
            : FakeReply(200, rig.user),
      );
      final engine = await openEngine(tester);
      await rig.pump(tester, engine, location: '/settings', size: _size);
      expect(find.text('Could not load'), findsOneWidget);
      fail = false;
      await tester.tap(find.text('Try again'));
      await settleReal(tester);
      expect(find.text('Could not load'), findsNothing);
      expect(find.text('Aarav Sharma'), findsOneWidget);
    });

    shellTest('an unknown section keeps the back button', (tester) async {
      await _open(tester, '/settings/zzz');
      expect(find.text('Page not found'), findsOneWidget);
      expect(find.byType(BackButton), findsOneWidget);
      await tester.tap(find.text('Go home'));
      await tester.pumpAndSettle();
      expect(find.text('Page not found'), findsNothing);
    });

    shellTest('licences paint on the app background', (tester) async {
      await _open(tester, '/settings');
      final colors = _colors(tester);
      await see(tester, find.text('Open-source licences'));
      await tester.tap(find.text('Open-source licences'));
      await tester.pumpAndSettle();
      final theme = Theme.of(tester.element(find.byType(LicensePage)));
      expect(theme.cardColor, colors.bg);
      expect(theme.appBarTheme.backgroundColor, colors.bg);
    });
  });

  group('pages', () {
    shellTest('a failed ledger read can be retried from the page', (
      tester,
    ) async {
      var calls = 0;
      await _open(
        tester,
        '/profile',
        overrides: [
          ledgerProvider.overrideWith(
            (ref) => calls++ == 0
                ? Stream<List<LedgerEntry>>.error(StateError('tour'))
                : Stream.value(const <LedgerEntry>[]),
          ),
        ],
      );
      expect(find.text('Could not load'), findsOneWidget);
      await tester.ensureVisible(find.text('Try again'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Could not load'), findsNothing);
    });

    for (final route in ['/year', '/banks']) {
      shellTest(
        '$route: a failed ledger shows the error, not the empty state',
        (tester) async {
          await _open(tester, route, budget: true, overrides: [_failingLedger]);
          expect(find.text('Could not load'), findsOneWidget);
          expect(find.text('Set a budget first'), findsNothing);
          expect(find.text('No accounts yet'), findsNothing);
          expect(find.text('Try again'), findsOneWidget);
        },
      );
    }

    shellTest('year tiles: a caption over the value', (tester) async {
      await _open(
        tester,
        '/year',
        budget: true,
        overrides: [
          ledgerOf([entry(id: 1, paise: 100, at: DateTime.utc(2026, 12, 2))]),
        ],
      );
      final label = tester.getRect(find.text('Best month'));
      final value = tester.getRect(find.textContaining(' · '));
      expect(value.top, greaterThan(label.bottom - 1));
      expect(value.left, moreOrLessEquals(label.left, epsilon: 1));
    });

    shellTest('help: what-is-new items line up behind teal bullets', (
      tester,
    ) async {
      await _open(tester, '/help');
      final lefts = {
        for (final t in ['Orbs', 'Split limit', 'Trends'])
          tester.getRect(find.text(t)).left,
      };
      expect(lefts, hasLength(1));
    });
  });
}
