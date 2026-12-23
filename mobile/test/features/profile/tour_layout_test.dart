// Pins the fixes from the dark real-device tour (2026-12-07) of the profile
// and settings screens.
import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/features/profile/profile_frame.dart';
import 'package:fincy/widgets/fincy_scaffold.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy/widgets/list_row.dart';
import 'package:fincy/widgets/fincy_toggle.dart';
import 'dart:ui' show Tristate;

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
    shellTest('phone grouped on the member card', (tester) async {
      await _open(tester, '/profile');
      expect(find.text('+91 98765 43210'), findsOneWidget);
    });

    shellTest('edit: with the keyboard up Save stays under the fields', (
      tester,
    ) async {
      await _open(tester, '/profile/edit');
      await tester.showKeyboard(find.byType(TextField).first);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      final email = tester.getRect(find.byType(TextField).last);
      final save = tester.getRect(find.text('Save'));
      expect(email.bottom, lessThan(save.top));
      expect(tester.testTextInput.isVisible, isTrue, reason: 'focus is kept');
    });
  });

  group('settings', () {
    shellTest('chosen theme told, switch rows wrap', (tester) async {
      await _open(tester, '/settings/appearance');
      // Following the phone is what is on; neither card is picked.
      bool picked(String key) =>
          tester
              .getSemantics(find.byKey(ValueKey(key)))
              .flagsCollection
              .isSelected ==
          Tristate.isTrue;
      expect(picked('theme-paper'), isFalse);
      expect(picked('theme-ink'), isFalse);
      await tester.tap(find.byKey(const ValueKey('theme-ink')));
      await settleReal(tester);
      expect(picked('theme-ink'), isTrue);
      expect(picked('theme-paper'), isFalse);

      await see(tester, find.text('Shows ₹ •••• until you tap the total'));
      final sub = tester.widget<Text>(
        find.text('Shows ₹ •••• until you tap the total'),
      );
      expect(sub.maxLines, isNull);
      expect(sub.overflow, isNull);

      // The whole row flips the switch.
      await see(tester, find.text('Hide amounts on Home'));
      await tester.tap(find.text('Hide amounts on Home'));
      await settleReal(tester);
      final toggle = find.descendant(
        of: find.widgetWithText(SwitchRow, 'Hide amounts on Home'),
        matching: find.byType(FincyToggle),
      );
      expect(tester.widget<FincyToggle>(toggle).value, isTrue);
    });

    shellTest('profile failed to load: the card says so and retries', (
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
      await rig.pump(tester, engine, location: '/profile', size: _size);
      await see(tester, find.text('Try again'));
      expect(find.text("Can't reach Fincy"), findsOneWidget);
      fail = false;
      await tester.tap(find.text('Try again'));
      await settleReal(tester);
      expect(find.text("Can't reach Fincy"), findsNothing);
      await see(tester, find.text('Invite friends'));
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
      await tester.pumpAndSettle();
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
      await _open(tester, '/settings/about');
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

    shellTest('year facts: the value sits beside its label', (tester) async {
      await _open(
        tester,
        '/year',
        budget: true,
        overrides: [
          ledgerOf([entry(id: 1, paise: 100, at: DateTime.utc(2026, 12, 2))]),
        ],
      );
      final row = find.ancestor(
        of: find.text('Best month'),
        matching: find.byType(ListRow),
      );
      await tester.scrollUntilVisible(
        find.text('Best month'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.descendant(of: row, matching: find.textContaining(' · ')),
        findsOneWidget,
      );
    });

    shellTest('help: what-is-new items line up', (tester) async {
      await _open(tester, '/help');
      final lefts = {
        for (final t in ['New look', 'Split limit', 'Trends'])
          tester.getRect(find.text(t)).left,
      };
      expect(lefts, hasLength(1));
    });
  });
}
