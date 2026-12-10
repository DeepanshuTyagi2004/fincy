import 'package:fincy/app/category_order.dart';
import 'package:fincy/app/theme/fincy_theme.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pumps [child] in a Fincy MaterialApp with the edge cases of UI_RULES.md §6
/// set by [MediaQuery] overrides.
Future<void> pumpFincy(
  WidgetTester tester,
  Widget child, {
  bool dark = true,
  double textScale = 1,
  Size size = const Size(390, 844),
  EdgeInsets padding = EdgeInsets.zero,
  EdgeInsets viewInsets = EdgeInsets.zero,
  bool disableAnimations = false,
  bool settle = true,
  List<String>? rank,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    _scoped(
      rank,
      MaterialApp(
        theme: FincyTheme.light(),
        darkTheme: FincyTheme.dark(),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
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
            padding: padding,
            viewPadding: padding,
            viewInsets: viewInsets,
            disableAnimations: disableAnimations,
          ),
          child: app!,
        ),
        home: child,
      ),
    ),
  );
  if (settle) await tester.pumpAndSettle();
}

/// The app in a provider scope that ranks categories as [rank] (best first),
/// for a screen that lists categories. No [rank]: no scope, so a [child] that
/// brings its own `ProviderScope` is the only one.
Widget _scoped(List<String>? rank, Widget app) => rank == null
    ? app
    : ProviderScope(
        overrides: [
          categoryRankProvider.overrideWith((ref) => Stream.value(rank)),
        ],
        child: app,
      );

/// Notch and home indicator of a modern iPhone.
const notch = EdgeInsets.only(top: 59, bottom: 34);

/// A 320 x 568 dp phone.
const smallPhone = Size(320, 568);

/// True when nothing is animating or waiting for a frame.
bool isStill(WidgetTester tester) => !tester.binding.hasScheduledFrame;
