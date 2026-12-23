import 'dart:async';

import 'package:fincy/app/routes.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/insights/patterns_section.dart';
import 'package:fincy/features/insights/insights_providers.dart';
import 'package:fincy/features/linked/link_suggestion_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_fincy.dart';
import '../../support/shell_harness.dart';

Future<void> _wait(WidgetTester tester, int ms) async {
  await tester.runAsync(() => Future<void>.delayed(Duration(milliseconds: ms)));
  await tester.pump();
}

void main() {
  shellTest('the linked row stays through a re-read, still there at settle', (
    tester,
  ) async {
    final engine = await openEngine(
      tester,
      messages: [
        fixtureSms('slice_upi_sent', receivedAt: DateTime.utc(2026, 12, 5, 6)),
        fixtureSms(
          'icici_upi_credit',
          receivedAt: DateTime.utc(2026, 12, 5, 9),
        ),
      ],
    );
    final settled = StreamController<bool>.broadcast();
    addTearDown(settled.close);
    await pumpApp(
      tester,
      engine,
      size: const Size(390, 2400),
      initialLocation: Routes.insights,
      overrides: [
        settledProvider.overrideWith((ref) async* {
          yield true;
          yield* settled.stream;
        }),
      ],
    );
    await _wait(tester, 300);
    expect(find.text('Linked payments?'), findsOneWidget);
    final cards = find.byWidgetPredicate(
      (w) => w.key.toString().contains('link-mini-'),
    );
    expect(cards, findsOneWidget);

    // A deep pull: the read starts and the ledger is read again meanwhile.
    final container = ProviderScope.containerOf(
      tester.element(find.byType(LinkSuggestionSection)),
    );
    settled.add(false);
    await _wait(tester, 50);
    container.invalidate(ledgerProvider);
    for (var i = 0; i < 4; i++) {
      await _wait(tester, 100);
      expect(find.text('Linked payments?'), findsOneWidget);
      expect(cards, findsOneWidget);
    }

    settled.add(true);
    await _wait(tester, 300);
    expect(cards, findsOneWidget);
  });

  shellTest('Your patterns keeps its list through a re-read', (tester) async {
    final engine = await openEngine(tester);
    final settled = StreamController<bool>.broadcast();
    addTearDown(settled.close);
    await pumpFincy(
      tester,
      ProviderScope(
        overrides: [
          engineProvider.overrideWithValue(engine),
          habitsProvider.overrideWith((ref) async => null),
          settledProvider.overrideWith((ref) async* {
            yield true;
            yield* settled.stream;
          }),
        ],
        child: const Scaffold(body: PatternsSection()),
      ),
      settle: false,
    );
    await _wait(tester, 300);
    expect(find.text('No patterns yet'), findsOneWidget);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(PatternsSection)),
    );
    settled.add(false);
    await _wait(tester, 50);
    container.invalidate(ledgerProvider);
    for (var i = 0; i < 3; i++) {
      await _wait(tester, 100);
      expect(find.text('No patterns yet'), findsOneWidget);
      expect(find.text('Looking for your patterns'), findsNothing);
    }
  });
}
