import 'package:fincy/app/clock.dart';
import 'package:fincy/app/mask_amounts.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/app/theme/fincy_theme.dart';
import 'package:fincy/features/splits/new_split_page.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/shell_harness.dart';

/// 2026-12-10 11:30 IST.
final todayNow = DateTime.utc(2026, 12, 10, 6);

/// A payment of today to a store: not sorted, and Fincy guesses Groceries.
IncomingSms guessed({int hour = 5}) => fixtureSms(
  'hdfc_upi_sent',
  receivedAt: DateTime.utc(2026, 12, 10, hour),
  rename: const {'SWIGGY': 'RAJU STORE'},
);

/// A payment of today to a one-word name: not sorted, and no guess.
IncomingSms noGuess({int hour = 5}) => fixtureSms(
  'sbi_upi_debit',
  receivedAt: DateTime.utc(2026, 12, 10, hour),
  rename: const {'CHAI POINT': 'MOHAN'},
);

/// A payment of today a known merchant sorted already.
IncomingSms known({int hour = 5}) =>
    fixtureSms('icici_upi_debit', receivedAt: DateTime.utc(2026, 12, 10, hour));

Future<List<TodayPayment>> todayOf(WidgetTester t, FincyEngine engine) async =>
    (await t.runAsync(
      () => engine.watchTodayPayments(now: () => todayNow).first,
    ))!;

Future<void> settleReal(WidgetTester t) async {
  await t.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await t.pumpAndSettle();
}

/// Mounts [child] at `/` with the routes the Today deck pushes to.
Future<void> mountToday(
  WidgetTester t,
  Widget child, {
  FincyEngine? engine,
  bool firstRead = false,
  List<Override> overrides = const [],
  Size size = const Size(390, 1600),
  double textScale = 1,
  bool masked = false,
  bool dark = true,
  bool settle = true,
  bool scroll = true,
  bool disableAnimations = false,
  DateTime? now,
  bool settled = true,
  void Function(Object? extra)? onSplitNew,
  void Function(Object? extra)? onToday,
}) async {
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(
          body: AmountMask(
            masked: masked,
            child: scroll ? SingleChildScrollView(child: child) : child,
          ),
        ),
      ),
      GoRoute(
        path: Routes.home,
        builder: (_, _) => const Scaffold(body: Text('home page')),
      ),
      GoRoute(
        path: Routes.today,
        builder: (_, state) {
          onToday?.call(state.extra);
          return const Scaffold(body: Text('today page'));
        },
      ),
      GoRoute(
        path: Routes.splitNew,
        builder: (_, state) {
          onSplitNew?.call(state.extra);
          return const Scaffold(body: Text('split page'));
        },
      ),
    ],
  );
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        engineProvider.overrideWith(
          (ref) => engine ?? (throw StateError('no engine')),
        ),
        if (settled) settledProvider.overrideWithValue(const AsyncData(true)),
        firstReadProvider.overrideWithValue(firstRead),
        ambientMotionProvider.overrideWithValue(false),
        clockSourceProvider.overrideWithValue(() => now ?? todayNow),
        nowProvider.overrideWithValue(now ?? todayNow),
        ...overrides,
      ],
      child: MaterialApp.router(
        routerConfig: router,
        theme: dark ? FincyTheme.dark() : FincyTheme.light(),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            disableAnimations: disableAnimations,
          ),
          child: app!,
        ),
      ),
    ),
  );
  if (settle) await settleReal(t);
}

/// `splitNew` is pushed with these args.
SplitNewArgs splitArgs(Object? extra) => extra! as SplitNewArgs;
