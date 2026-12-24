import 'package:fincy/app/catch_up.dart';
import 'package:fincy/app/theme/fincy_theme.dart';
import 'package:fincy/app/theme/frame_tokens.dart';
import 'package:fincy/app/theme/refresh_tokens.dart';
import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:fincy/widgets/fincy_wave.dart';
import 'package:fincy/widgets/refresh_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_test/flutter_test.dart';

final _going = StateProvider<bool>((ref) => false);
const _started = 'Re-reading all messages';
const _tooSoon = 'Up to date · checked for new messages';
const _pill = ValueKey('refresh-pill');

Future<ProviderContainer> _open(
  WidgetTester tester, {
  required Widget Function(BuildContext) button,
  double scale = 1,
  Size size = const Size(400, 800),
  bool reduced = false,
  EdgeInsets padding = EdgeInsets.zero,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    overrides: [readGoingProvider.overrideWith((ref) => ref.watch(_going))],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: FincyTheme.dark(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: reduced,
            padding: padding,
          ),
          child: child!,
        ),
        home: Scaffold(body: Builder(builder: button)),
      ),
    ),
  );
  return container;
}

Widget _show(
  String text,
  bool working,
  void Function(RefreshPillHandle?) got,
) => Builder(
  builder: (context) => TextButton(
    onPressed: () =>
        got(showRefreshPill(context, text: text, working: working)),
    child: const Text('go'),
  ),
);

Future<void> _go(WidgetTester tester) async {
  await tester.tap(find.text('go'));
  await tester.pump();
  await tester.pump();
}

Future<void> _gone(WidgetTester tester, Duration wait) async {
  await tester.pump(wait);
  await tester.pump(const Duration(seconds: 1));
}

WavePainter _wave(WidgetTester tester) =>
    tester
            .widget<CustomPaint>(
              find.byWidgetPredicate(
                (w) => w is CustomPaint && w.painter is WavePainter,
              ),
            )
            .painter!
        as WavePainter;

void main() {
  testWidgets('re-reading: moving wave, stays, gone when reads end', (
    tester,
  ) async {
    final c = await _open(tester, button: (_) => _show(_started, true, (_) {}));
    await _go(tester);
    expect(find.text(_started), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(find.text(_started), findsOneWidget);
    expect(_wave(tester).moving, isTrue);
    final first = _wave(tester).cycle.value;
    await tester.pump(FrameTokens.wavePeriod ~/ 3);
    expect(_wave(tester).cycle.value, isNot(first));
    c.read(_going.notifier).state = true;
    await tester.pump();
    expect(find.text(_started), findsOneWidget);
    c.read(_going.notifier).state = false;
    await _gone(tester, Duration.zero);
    expect(find.text(_started), findsNothing);
  });

  testWidgets('settle: removes it when no read goes, else waits for the end', (
    tester,
  ) async {
    RefreshPillHandle? handle;
    final c = await _open(
      tester,
      button: (_) => _show(_started, true, (h) => handle = h),
    );
    await _go(tester);
    c.read(_going.notifier).state = true;
    await tester.pump();
    handle!.settle();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(_started), findsOneWidget);
    c.read(_going.notifier).state = false;
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(_started), findsNothing);

    await _go(tester);
    handle!.settle();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(_started), findsNothing);
  });

  testWidgets('safety timeout removes a pill whose reads never report', (
    tester,
  ) async {
    await _open(tester, button: (_) => _show(_started, true, (_) {}));
    await _go(tester);
    await _gone(tester, RefreshTokens.pillSafety);
    expect(find.text(_started), findsNothing);
  });

  testWidgets('already done: still wave, gone after the hold', (tester) async {
    await _open(tester, button: (_) => _show(_tooSoon, false, (_) {}));
    await _go(tester);
    expect(find.text(_tooSoon), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(_wave(tester).moving, isFalse);
    expect(find.text(_tooSoon), findsOneWidget);
    await _gone(tester, RefreshTokens.pillDoneHold);
    expect(find.text(_tooSoon), findsNothing);
  });

  testWidgets('a second pill replaces the first', (tester) async {
    late BuildContext ctx;
    await _open(
      tester,
      button: (c) {
        ctx = c;
        return const SizedBox();
      },
    );
    showRefreshPill(ctx, text: 'one', working: true);
    await tester.pump();
    showRefreshPill(ctx, text: 'two', working: false);
    await tester.pump();
    await tester.pump();
    expect(find.text('one'), findsNothing);
    expect(find.text('two'), findsOneWidget);
    await _gone(tester, RefreshTokens.pillDoneHold);
    expect(find.text('two'), findsNothing);
  });

  testWidgets('no overlay: nothing shown', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      Builder(
        builder: (c) {
          ctx = c;
          return const SizedBox();
        },
      ),
    );
    expect(showRefreshPill(ctx, text: 'x', working: true), isNull);
  });

  testWidgets('reduced motion: nothing animates, hides at once', (
    tester,
  ) async {
    await _open(
      tester,
      reduced: true,
      button: (_) => _show(_started, true, (_) {}),
    );
    await _go(tester);
    expect(find.text(_started), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pump(RefreshTokens.pillSafety);
    await tester.pump();
    expect(find.text(_started), findsNothing);
  });

  testWidgets('the wave stops when the pill turns static', (tester) async {
    Widget pill(bool pulsing) => MaterialApp(
      theme: FincyTheme.dark(),
      home: Scaffold(
        body: RefreshPill(text: 'x', pulsing: pulsing),
      ),
    );
    await tester.pumpWidget(pill(true));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(pill(false));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('320 dp at 2.0 text: one line, no overflow', (tester) async {
    await _open(
      tester,
      size: const Size(320, 568),
      scale: 2,
      button: (_) => _show(_tooSoon, false, (_) {}),
    );
    await _go(tester);
    expect(tester.takeException(), isNull);
    final box = tester.getRect(find.byKey(_pill));
    expect(box.left, greaterThanOrEqualTo(Space.s16));
    expect(box.right, lessThanOrEqualTo(320 - Space.s16));
    await _gone(tester, RefreshTokens.pillDoneHold);
  });

  testWidgets('sits below the status bar, centred, not blocking touches', (
    tester,
  ) async {
    var taps = 0;
    await _open(
      tester,
      padding: const EdgeInsets.only(top: 40),
      button: (_) => Column(
        children: [
          _show(_tooSoon, false, (_) {}),
          const Spacer(),
          GestureDetector(
            onTap: () => taps++,
            child: const SizedBox(width: 100, height: 100, child: Text('hit')),
          ),
        ],
      ),
    );
    await _go(tester);
    await tester.pump(const Duration(seconds: 1));
    final box = tester.getRect(find.byKey(_pill));
    expect(box.top, closeTo(40 + Space.s8, 1));
    expect(box.center.dx, closeTo(200, 1));
    await tester.tap(find.text('hit'));
    expect(taps, 1);
    await _gone(tester, RefreshTokens.pillDoneHold);
  });

  testWidgets('is a live region carrying its text', (tester) async {
    final handle = tester.ensureSemantics();
    await _open(tester, button: (_) => _show(_tooSoon, false, (_) {}));
    await _go(tester);
    await tester.pump(const Duration(seconds: 1));
    final node = tester.getSemantics(find.byKey(_pill));
    expect(node.label, contains(_tooSoon));
    expect(node.flagsCollection.isLiveRegion, isTrue);
    handle.dispose();
    await _gone(tester, RefreshTokens.pillDoneHold);
  });
}
