import 'package:fincy/app/clock.dart';
import 'package:fincy/app/format.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/app/theme/fincy_theme.dart';
import 'package:fincy/features/sorting/period_label.dart';
import 'package:fincy/features/sorting/sorting_providers.dart';
import 'package:fincy/features/sorting/uncategorised_line.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../../support/memory_key_store.dart';

QuestionPeriod _months(int fy, int fm, int ty, int tm) =>
    (fromUtc: istDayStartUtc(fy, fm, 1), toUtc: istDayStartUtc(ty, tm, 1));

QuestionPeriod _days(int fy, int fm, int fd, int ty, int tm, int td) =>
    (fromUtc: istDayStartUtc(fy, fm, fd), toUtc: istDayStartUtc(ty, tm, td));

final _nov = _months(2026, 11, 2026, 12);

/// Noon IST on 24 December.
final _noon = DateTime.utc(2026, 12, 24, 6, 30);

class _BrokenKeys extends MemoryKeyStore {
  @override
  Future<List<int>?> read(String name) async => throw StateError('store');

  @override
  Future<void> write(String name, List<int> bytes) async =>
      throw StateError('store');
}

/// The line in a router app; a push to `/just-paid` shows `pushed`.
Future<void> _pump(
  WidgetTester tester,
  AsyncValue<int> Function() count, {
  double textScale = 1,
  Size size = const Size(390, 844),
  MemoryKeyStore? keys,
  DateTime Function()? clock,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(body: UncategorisedLine(period: _nov)),
      ),
      GoRoute(
        path: Routes.justPaid,
        builder: (_, s) => Text('pushed ${s.uri}'),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        uncategorisedCountProvider(_nov).overrideWith((ref) => count()),
        keyStoreProvider.overrideWithValue(keys ?? MemoryKeyStore()),
        clockSourceProvider.overrideWithValue(clock ?? () => _noon),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        theme: FincyTheme.dark(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: app!,
        ),
      ),
    ),
  );
  await tester.pump();
  // The key store says whether it was put away today.
  await tester.pumpAndSettle();
}

const _line = ValueKey('uncategorised-line');

void main() {
  group('periodLabel', () {
    late AppLocalizations l10n;
    setUpAll(() => initializeDateFormatting('en'));
    setUp(() => l10n = lookupAppLocalizations(const Locale('en')));

    test('one whole month', () {
      expect(periodLabel(l10n, _nov), 'Nov 2026');
    });

    test('whole months in one year', () {
      expect(periodLabel(l10n, _months(2026, 9, 2026, 12)), 'Sep–Nov 2026');
    });

    test('whole months across a year end', () {
      expect(
        periodLabel(l10n, _months(2025, 11, 2026, 2)),
        'Nov 2025–Jan 2026',
      );
    });

    test('December alone ends at January 1', () {
      expect(periodLabel(l10n, _months(2026, 12, 2027, 1)), 'Dec 2026');
    });

    test('days in one month', () {
      expect(
        periodLabel(l10n, _days(2026, 11, 3, 2026, 11, 21)),
        '3–20 Nov 2026',
      );
    });

    test('a single day is one date, not a span', () {
      expect(periodLabel(l10n, _days(2026, 11, 3, 2026, 11, 4)), '3 Nov 2026');
      expect(periodLabel(l10n, _days(2026, 11, 1, 2026, 11, 2)), '1 Nov 2026');
    });

    test('days over two months of a year', () {
      expect(
        periodLabel(l10n, _days(2026, 10, 28, 2026, 11, 4)),
        '28 Oct–3 Nov 2026',
      );
    });

    test('days across a year end', () {
      expect(
        periodLabel(l10n, _days(2026, 12, 28, 2027, 1, 4)),
        '28 Dec 2026–3 Jan 2027',
      );
    });

    test('a month start with a day end is a span, not months', () {
      expect(
        periodLabel(l10n, _days(2026, 11, 1, 2026, 11, 21)),
        '1–20 Nov 2026',
      );
    });
  });

  group('Routes.justPaidIn', () {
    test('writes IST dates', () {
      expect(
        Routes.justPaidIn(_months(2025, 11, 2026, 2)),
        '/just-paid?from=2025-11-01&to=2026-02-01',
      );
    });

    test('round trips, also across a year end', () {
      for (final p in [
        _nov,
        _months(2025, 11, 2026, 2),
        _days(2026, 12, 28, 2027, 1, 4),
      ]) {
        expect(Routes.periodOf(Uri.parse(Routes.justPaidIn(p))), p);
      }
    });

    test('a second span round trips beside the first', () {
      final sep = _months(2026, 9, 2026, 10);
      final link = Routes.justPaidIn(sep, _nov);
      expect(
        link,
        '/just-paid?from=2026-09-01&to=2026-10-01'
        '&from2=2026-11-01&to2=2026-12-01',
      );
      expect(Routes.periodOf(Uri.parse(link)), sep);
      expect(Routes.alsoOf(Uri.parse(link)), _nov);
      expect(Routes.alsoOf(Uri.parse(Routes.justPaidIn(sep))), isNull);
    });

    test('a part-day end rounds up to the next IST day', () {
      final p = (
        fromUtc: istDayStartUtc(2026, 11, 1),
        toUtc: istDayStartUtc(2026, 11, 20).add(const Duration(hours: 3)),
      );
      expect(Routes.justPaidIn(p), '/just-paid?from=2026-11-01&to=2026-11-21');
      final late = (
        fromUtc: istDayStartUtc(2026, 12, 1),
        toUtc: istDayStartUtc(2027, 1, 1).add(const Duration(milliseconds: 1)),
      );
      expect(
        Routes.justPaidIn(late),
        '/just-paid?from=2026-12-01&to=2027-01-02',
      );
    });

    test('a bad or missing param means no period', () {
      for (final q in [
        '',
        '?from=2026-11-01',
        '?to=2026-12-01',
        '?from=nope&to=2026-12-01',
        '?from=2026-11-01&to=2026-13-01',
        '?from=2026-02-31&to=2026-03-05',
        '?from=2026-12-01&to=2026-11-01',
        '?from=2026-11-01&to=2026-11-01',
      ]) {
        expect(Routes.periodOf(Uri.parse('/just-paid$q')), isNull, reason: q);
      }
    });
  });

  group('UncategorisedLine', () {
    testWidgets('hidden at 0', (tester) async {
      await _pump(tester, () => const AsyncData(0));
      expect(find.byKey(_line), findsNothing);
    });

    testWidgets('hidden while loading', (tester) async {
      await _pump(tester, () => const AsyncLoading());
      expect(find.byKey(_line), findsNothing);
    });

    testWidgets('hidden on error', (tester) async {
      await _pump(tester, () => AsyncError(StateError('x'), StackTrace.empty));
      expect(find.byKey(_line), findsNothing);
    });

    testWidgets('copy at 1', (tester) async {
      await _pump(tester, () => const AsyncData(1));
      expect(
        find.text('1 payment left to categorise in Nov 2026'),
        findsOneWidget,
      );
      expect(find.text('Categorise'), findsOneWidget);
    });

    testWidgets('copy at 14', (tester) async {
      await _pump(tester, () => const AsyncData(14));
      expect(
        find.text('14 payments left to categorise in Nov 2026'),
        findsOneWidget,
      );
    });

    testWidgets('Categorise pushes the period route', (tester) async {
      await _pump(tester, () => const AsyncData(3));
      await tester.tap(find.byKey(const ValueKey('uncategorised-line-action')));
      await tester.pumpAndSettle();
      expect(
        find.text('pushed /just-paid?from=2026-11-01&to=2026-12-01'),
        findsOneWidget,
      );
    });

    testWidgets('offers the action to a screen reader', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, () => const AsyncData(3));
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              w.properties.label == 'Categorise' &&
              w.properties.button == true,
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('wraps at 200% text on a small phone', (tester) async {
      await _pump(
        tester,
        () => const AsyncData(14),
        textScale: 2,
        size: const Size(320, 568),
      );
      expect(tester.takeException(), isNull);
      // The action drops under the message.
      expect(
        tester
            .getTopLeft(find.byKey(const ValueKey('uncategorised-line-action')))
            .dy,
        greaterThan(
          tester.getTopLeft(find.byIcon(Icons.warning_amber_rounded)).dy,
        ),
      );
    });

    group('the cross', () {
      Future<void> dismiss(WidgetTester tester) async {
        await tester.tap(
          find.byKey(const ValueKey('uncategorised-line-dismiss')),
        );
        await tester.pumpAndSettle();
      }

      testWidgets('hides it for the day and it is back at 12 am', (
        tester,
      ) async {
        final keys = MemoryKeyStore();
        // 11:59 pm IST.
        var now = DateTime.utc(2026, 12, 24, 18, 29);
        await _pump(
          tester,
          () => const AsyncData(3),
          keys: keys,
          clock: () => now,
        );
        await dismiss(tester);
        expect(find.byKey(_line), findsNothing);
        // The app stays open past midnight.
        now = DateTime.utc(2026, 12, 24, 18, 30);
        await tester.pump(clockTick);
        await tester.pumpAndSettle();
        expect(find.byKey(_line), findsOneWidget);
      });

      testWidgets('is remembered over a restart, that day only', (
        tester,
      ) async {
        final keys = MemoryKeyStore();
        await _pump(tester, () => const AsyncData(3), keys: keys);
        await dismiss(tester);
        await tester.pumpWidget(const SizedBox());
        await _pump(tester, () => const AsyncData(3), keys: keys);
        expect(find.byKey(_line), findsNothing);
        await tester.pumpWidget(const SizedBox());
        await _pump(
          tester,
          () => const AsyncData(3),
          keys: keys,
          clock: () => _noon.add(const Duration(days: 1)),
        );
        expect(find.byKey(_line), findsOneWidget);
      });

      testWidgets('works for the session when the store is broken', (
        tester,
      ) async {
        await _pump(tester, () => const AsyncData(3), keys: _BrokenKeys());
        expect(find.byKey(_line), findsOneWidget);
        await dismiss(tester);
        expect(find.byKey(_line), findsNothing);
        expect(tester.takeException(), isNull);
      });
    });

    testWidgets('hides live when the count drops to 0', (tester) async {
      var n = 2;
      final container = ProviderContainer(
        overrides: [
          uncategorisedCountProvider(_nov).overrideWith((ref) => AsyncData(n)),
          keyStoreProvider.overrideWithValue(MemoryKeyStore()),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: FincyTheme.dark(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: UncategorisedLine(period: _nov)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(_line), findsOneWidget);
      n = 0;
      container.invalidate(uncategorisedCountProvider(_nov));
      await tester.pump();
      // It closes on the size spring (it no longer takes taps), then goes.
      await tester.pumpAndSettle();
      expect(find.byKey(_line), findsNothing);
      expect(tester.getSize(find.byType(UncategorisedLine)).height, 0);
    });
  });

  testWidgets('a new month loading keeps the line: no close and reopen', (
    tester,
  ) async {
    final dec = _months(2026, 12, 2027, 1);
    AsyncValue<int> decCount = const AsyncLoading();
    final container = ProviderContainer(
      overrides: [
        uncategorisedCountProvider(
          _nov,
        ).overrideWith((ref) => const AsyncData(2)),
        uncategorisedCountProvider(dec).overrideWith((ref) => decCount),
        keyStoreProvider.overrideWithValue(MemoryKeyStore()),
      ],
    );
    addTearDown(container.dispose);
    final period = ValueNotifier(_nov);
    addTearDown(period.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: FincyTheme.dark(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ValueListenableBuilder<QuestionPeriod>(
              valueListenable: period,
              builder: (context, p, _) =>
                  Column(children: [UncategorisedLine(period: p)]),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final line = find.byType(UncategorisedLine);
    final open = tester.getSize(line).height;
    expect(open, greaterThan(0));
    period.value = dec; // loading: nothing known for December yet
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.getSize(line).height, open);
    }
    decCount = const AsyncData(3);
    container.invalidate(uncategorisedCountProvider(dec));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.getSize(line).height, open);
    }
    expect(find.byKey(_line), findsOneWidget);
  });
}
