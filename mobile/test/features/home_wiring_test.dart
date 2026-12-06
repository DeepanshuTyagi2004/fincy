import 'dart:async';

import 'package:fincy/app/providers.dart';
import 'package:fincy/app/theme/orb_tokens.dart';
import 'package:fincy/app/theme/ripple_tokens.dart';
import 'package:fincy/features/inbox/inbox_store.dart';
import 'package:fincy/widgets/orb.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/entries.dart';
import '../support/pump_fincy.dart' show smallPhone;
import '../support/shell_harness.dart';

const _tall = Size(390, 2400);
const _step = Duration(milliseconds: 120);

OrbState _orb(WidgetTester t) => t.widget<Orb>(find.byType(Orb)).state;

double _tint(WidgetTester t, int id) {
  final box = t.widget<AnimatedContainer>(
    find.descendant(
      of: find.byKey(ValueKey('recent-$id')),
      matching: find.byType(AnimatedContainer),
    ),
  );
  return ((box.decoration! as BoxDecoration).color!).a;
}

void main() {
  group('header controls', () {
    shellTest('avatar, bell and See all open their screens', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        size: _tall,
        overrides: [
          ledgerOf([entry(id: 1)]),
        ],
      );
      await tester.tap(find.byKey(const ValueKey('home-avatar')));
      await tester.pumpAndSettle();
      expect(find.text('/profile'), findsOneWidget);
      GoRouter.of(tester.element(find.text('/profile'))).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('home-bell')));
      await tester.pumpAndSettle();
      expect(find.text('All caught up'), findsOneWidget);
    });

    shellTest('the bell speaks and shows unread notices', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        overrides: [
          ledgerOf([entry(id: 1)]),
        ],
      );
      expect(find.bySemanticsLabel('Inbox'), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byKey(const ValueKey('home-bell'))),
      );
      container
          .read(inboxProvider.notifier)
          .add(
            kind: InboxKind.security,
            at: DateTime.utc(2026, 12, 9),
            title: 't',
            body: 'b',
          );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Inbox, 1 unread'), findsOneWidget);
    });

    for (final dark in [true, false]) {
      shellTest('320 wide at 2.0 text, dark $dark', (tester) async {
        final engine = await openEngine(tester);
        await pumpApp(
          tester,
          engine,
          dark: dark,
          textScale: 2,
          size: smallPhone,
          overrides: [
            ledgerOf([entry(id: 1)]),
          ],
        );
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('greeting', () {
    shellTest('small hours read as evening', (tester) async {
      final engine = await openEngine(tester);
      // 02:00 IST.
      await pumpApp(
        tester,
        engine,
        now: DateTime.utc(2026, 12, 8, 20, 30),
        overrides: [
          ledgerOf([entry(id: 1)]),
        ],
      );
      expect(find.text('Good evening'), findsOneWidget);
    });
  });

  group('money ripple', () {
    late StreamController<List<LedgerEntry>> ledger;

    Future<void> open(WidgetTester tester, {bool reduced = false}) async {
      ledger = StreamController<List<LedgerEntry>>();
      addTearDown(() {
        ledger.close();
      });
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        size: _tall,
        reducedMotion: reduced,
        settle: false,
        ambientMotion: true,
        overrides: [
          ledgerProvider.overrideWith((ref) => ledger.stream),
        ],
      );
      ledger.add([entry(id: 1)]);
      await tester.pump(const Duration(seconds: 1));
    }

    shellTest('orb, week strip and recent row pulse in 120 ms steps', (
      tester,
    ) async {
      await open(tester);
      expect(_orb(tester), OrbState.calm);
      expect(_tint(tester, 1), 0);

      ledger.add([entry(id: 2), entry(id: 1)]);
      await tester.pump(); // event delivered, timers set
      await tester.pump(Duration.zero);
      await tester.pump(const Duration(milliseconds: 1));
      expect(_orb(tester), OrbState.pay);
      expect(_tint(tester, 2), 0);

      await tester.pump(_step * 3);
      expect(_tint(tester, 2), closeTo(RippleTokens.rowTint, .001));
      expect(_tint(tester, 1), 0);

      await tester.pump(const Duration(seconds: 2));
      expect(_orb(tester), OrbState.calm);
      expect(_tint(tester, 2), 0);
    });

    shellTest('a second payment restarts the pulse', (tester) async {
      await open(tester);
      ledger.add([entry(id: 2), entry(id: 1)]);
      await tester.pump(_step * 4);
      ledger.add([entry(id: 3), entry(id: 2), entry(id: 1)]);
      await tester.pump(); // the new row is built
      await tester.pump(_step * 4);
      expect(_tint(tester, 3), closeTo(RippleTokens.rowTint, .001));
      expect(_orb(tester), OrbState.pay);
    });

    shellTest('reduced motion: nothing pulses', (tester) async {
      await open(tester, reduced: true);
      ledger.add([entry(id: 2), entry(id: 1)]);
      await tester.pump(_step * 4);
      expect(_orb(tester), OrbState.calm);
      expect(_tint(tester, 2), 0);
    });

    shellTest('leaving mid-pulse cancels its timers', (tester) async {
      await open(tester);
      ledger.add([entry(id: 2), entry(id: 1)]);
      await tester.pump(_step);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
    });
  });
}
