import 'dart:async';

import 'package:fincy/app/async_keep.dart';
import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/calendar/month_calendar_card.dart';
import 'package:fincy/features/transaction/transaction_row.dart';
import 'package:fincy/widgets/states.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/premium_support.dart';
import '../support/shell_harness.dart';

/// #115: a screen keeps showing its last settled content while its provider
/// rebuilds during a read, and loading shows only when there is none yet.

Future<StreamController<bool>> _open(WidgetTester tester, String path) async {
  final settled = StreamController<bool>();
  addTearDown(settled.close);
  final rig = await PremiumRig.create();
  final engine = await openEngine(tester, messages: sampleMessages);
  await tester.runAsync(() => engine.setBudget(monthlyPaise: 100000000));
  await pumpApp(
    tester,
    engine,
    initialLocation: path,
    reducedMotion: true,
    keys: rig.keys,
    settle: false,
    overrides: [
      ...rig.screenOverrides(),
      entitlementProvider.overrideWithValue(const Entitlement(premium: true)),
      settledProvider.overrideWith((ref) => settled.stream),
    ],
  );
  return settled;
}

Future<void> _set(
  WidgetTester tester,
  StreamController<bool> settled,
  bool value,
) async {
  settled.add(value);
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

/// A read starts and the ledger is read again meanwhile (a pull to refresh):
/// every settled-gated provider rebuilds while unsettled. [stays] must hold
/// at every step, then once more after the settle.
Future<void> _reread(
  WidgetTester tester,
  StreamController<bool> settled,
  void Function() stays,
) async {
  await _set(tester, settled, true);
  stays();
  final container = ProviderScope.containerOf(
    tester.element(find.byType(Scaffold).first),
  );
  await _set(tester, settled, false);
  container.invalidate(ledgerProvider);
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    stays();
    expect(find.byType(LoadingState), findsNothing);
    expect(find.byType(ReadingState), findsNothing);
  }
  await _set(tester, settled, true);
  stays();
  expect(find.byType(LoadingState), findsNothing);
}

void main() {
  shellTest('Home: the month card stays through a re-read', (tester) async {
    final settled = await _open(tester, '/home');
    await _reread(
      tester,
      settled,
      () => expect(find.byType(MonthCalendarCard), findsOneWidget),
    );
  });

  shellTest('Insights: totals, top spends and tiles stay through a re-read', (
    tester,
  ) async {
    final settled = await _open(tester, '/insights');
    await _reread(tester, settled, () {
      expect(find.text('Spent'), findsWidgets);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  });

  shellTest('Budgets: usage stays through a re-read', (tester) async {
    final settled = await _open(tester, '/budgets');
    await _reread(
      tester,
      settled,
      () => expect(
        find.bySemanticsLabel(RegExp('^Overall, .* of ')),
        findsOneWidget,
      ),
    );
  });

  shellTest('Transactions: month card and rows stay through a re-read', (
    tester,
  ) async {
    final settled = await _open(tester, '/transactions');
    await _set(tester, settled, true);
    final rows = find.byType(TransactionRow).evaluate().length;
    expect(rows, greaterThan(0));
    await _reread(
      tester,
      settled,
      () => expect(find.byType(TransactionRow), findsNWidgets(rows)),
    );
  });

  test(
    'whenKept: data while reloading, loading only without a value',
    () async {
      final gate = <Completer<int>>[];
      final provider = FutureProvider<int>((ref) {
        gate.add(Completer<int>());
        return gate.last.future;
      });
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.listen(provider, (_, _) {});
      String show() => container
          .read(provider)
          .whenKept(
            data: (d) => 'data $d',
            error: (e, _) => 'error $e',
            loading: () => 'loading',
          );
      expect(show(), 'loading');
      gate.last.complete(1);
      await container.read(provider.future);
      expect(show(), 'data 1');
      container.invalidate(provider);
      expect(container.read(provider).isLoading, isTrue);
      expect(show(), 'data 1');
    },
  );
}
