import 'dart:async';

import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/app/theme/fincy_theme.dart';
import 'package:fincy/app/theme/refresh_tokens.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:fincy/widgets/fincy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The two-stage pull to refresh (#123, #124): the whole page follows the
/// pull, a short pull checks for new messages, a deep one re-reads everything,
/// and the page springs straight back up.
void main() {
  const listKey = Key('list');
  const pullMore = 'Pull more to re-read everything';
  const release = 'Release to re-read everything';

  var quick = 0;
  var hard = 0;
  var haptics = 0;

  setUp(() {
    quick = 0;
    hard = 0;
    haptics = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate' &&
              call.arguments == 'HapticFeedbackType.lightImpact') {
            haptics++;
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<void> pump(
    WidgetTester tester, {
    bool withHard = true,
    ScrollPhysics parent = const ClampingScrollPhysics(),
    Future<void> Function()? onRefresh,
    Future<void> Function()? onHardRefresh,
    bool reduced = false,
    double textScale = 1,
    Size size = const Size(400, 800),
    Widget? extra,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: FincyTheme.dark(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: reduced,
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: FincyRefresh(
            onRefresh: onRefresh ?? () async => quick++,
            onHardRefresh: withHard
                ? (onHardRefresh ?? () async => hard++)
                : null,
            child: ListView(
              key: listKey,
              physics: AlwaysScrollableScrollPhysics(parent: parent),
              children: [
                const SizedBox(height: 120, child: Text('row')),
                ?extra,
              ],
            ),
          ),
        ),
      ),
    );
  }

  double offset(WidgetTester tester) =>
      tester.getTopLeft(find.byKey(listKey)).dy;

  /// Holds a finger down and drags [dy] down in small steps.
  Future<TestGesture> pull(WidgetTester tester, double dy) async {
    final g = await tester.startGesture(const Offset(100, 300));
    for (var moved = 0.0; moved < dy; moved += 10) {
      await g.moveBy(const Offset(0, 10));
      await tester.pump(const Duration(milliseconds: 16));
    }
    return g;
  }

  Future<void> letGo(WidgetTester tester, TestGesture g) async {
    await g.up();
    await tester.pump();
  }

  Future<void> pullAndRelease(WidgetTester tester, double dy) async {
    await letGo(tester, await pull(tester, dy));
    await tester.pumpAndSettle();
  }

  testWidgets('a short pull calls only onRefresh', (tester) async {
    await pump(tester);
    await pullAndRelease(tester, 130);
    expect((quick, hard), (1, 0));
  });

  testWidgets('a deep pull calls only onHardRefresh', (tester) async {
    await pump(tester);
    await pullAndRelease(tester, 320);
    expect((quick, hard), (0, 1));
  });

  testWidgets('a pull cancelled past a stage refreshes nothing, page rests', (
    tester,
  ) async {
    await pump(tester);
    final g = await pull(tester, 200);
    expect(offset(tester), greaterThan(0));
    await g.cancel();
    await tester.pumpAndSettle();
    expect((quick, hard), (0, 0));
    expect(offset(tester), 0);
  });

  testWidgets('a pull under the first stage calls nothing', (tester) async {
    await pump(tester);
    await pullAndRelease(tester, 40);
    expect((quick, hard), (0, 0));
    expect(offset(tester), 0);
  });

  testWidgets('without onHardRefresh a deep pull refreshes, with no text', (
    tester,
  ) async {
    await pump(tester, withHard: false);
    final g = await pull(tester, 320);
    expect(find.text(pullMore), findsNothing);
    expect(find.text(release), findsNothing);
    await letGo(tester, g);
    await tester.pumpAndSettle();
    expect((quick, hard), (1, 0));
  });

  testWidgets('the text asks for more, then turns to release past stage 2', (
    tester,
  ) async {
    await pump(tester);
    final g = await pull(tester, 130);
    expect(find.text(pullMore), findsOneWidget);
    expect(find.text(release), findsNothing);
    final mid = tester.widget<Text>(find.text(pullMore));
    expect(
      mid.style?.color,
      isNot(tester.element(find.text(pullMore)).fincyColors.accent),
    );

    await g.moveBy(const Offset(0, 100));
    await tester.pump();
    expect(find.text(release), findsOneWidget);
    final deep = tester.widget<Text>(find.text(release));
    expect(
      deep.style?.color,
      tester.element(find.text(release)).fincyColors.accent,
    );
    await letGo(tester, g);
    await tester.pumpAndSettle();
  });

  testWidgets('the text is faint at the start of the pull', (tester) async {
    await pump(tester);
    final g = await pull(tester, 30);
    expect(
      tester
          .widget<Opacity>(
            find.ancestor(
              of: find.text(pullMore),
              matching: find.byType(Opacity),
            ),
          )
          .opacity,
      0,
    );
    await letGo(tester, g);
    await tester.pumpAndSettle();
  });

  testWidgets('ticks once each time stage 2 is crossed', (tester) async {
    await pump(tester);
    final g = await pull(tester, 200);
    expect(haptics, 1);
    await g.moveBy(const Offset(0, 60));
    await tester.pump();
    expect(haptics, 1, reason: 'still past stage 2');
    await g.moveBy(const Offset(0, -200));
    await tester.pump();
    await g.moveBy(const Offset(0, 200));
    await tester.pump();
    expect(haptics, 2, reason: 'crossed again');
    await letGo(tester, g);
    await tester.pumpAndSettle();
  });

  testWidgets('no tick without onHardRefresh', (tester) async {
    await pump(tester, withHard: false);
    await pullAndRelease(tester, 320);
    expect(haptics, 0);
  });

  testWidgets('the opened space is the opaque page background (#124)', (
    tester,
  ) async {
    await pump(tester);
    final g = await pull(tester, 130);
    final space = find.ancestor(
      of: find.byType(CustomPaint),
      matching: find.byType(ColoredBox),
    );
    final band = tester.widget<ColoredBox>(space.first);
    expect(band.color, tester.element(space.first).fincyColors.bg);
    expect(band.color.a, 1);
    // The band covers exactly the gap the page left.
    expect(tester.getSize(space.first).height, closeTo(offset(tester), .01));
    await letGo(tester, g);
    await tester.pumpAndSettle();
  });

  testWidgets('the hint is readable and sits just above the wave', (
    tester,
  ) async {
    await pump(tester);
    final g = await pull(tester, 130);
    final colors = tester.element(find.text(pullMore)).fincyColors;
    final body = Theme.of(tester.element(find.text(pullMore))).textTheme;
    final soft = tester.widget<Text>(find.text(pullMore)).style!;
    expect(soft.color, colors.text2);
    expect(soft.fontSize, body.bodyMedium!.fontSize);
    final gap = offset(tester);
    // Bottom edge of the text clears the wave's resting line.
    expect(
      tester.getBottomLeft(find.text(pullMore)).dy,
      lessThanOrEqualTo(
        gap - RefreshTokens.waveBaseline - RefreshTokens.textGap + .01,
      ),
    );
    expect(tester.getTopLeft(find.text(pullMore)).dy, greaterThanOrEqualTo(0));
    await g.moveBy(const Offset(0, 100));
    await tester.pump();
    final deep = tester.widget<Text>(find.text(release)).style!;
    expect((deep.color, deep.fontWeight), (colors.accent, FontWeight.w600));
    await letGo(tester, g);
    await tester.pumpAndSettle();
  });

  testWidgets('the page follows the pull, resists past stage 2, is capped', (
    tester,
  ) async {
    await pump(tester);
    final g = await pull(tester, 100);
    final shallow = offset(tester);
    expect(shallow, inInclusiveRange(60, 100));
    await g.moveBy(const Offset(0, 40));
    await tester.pump();
    expect(offset(tester), greaterThan(shallow));
    await g.moveBy(const Offset(0, 700));
    await tester.pump();
    expect(offset(tester), RefreshTokens.maxPull);
    await letGo(tester, g);
    await tester.pumpAndSettle();
  });

  testWidgets('the page is back at 0 at once; the callback is not awaited', (
    tester,
  ) async {
    final done = Completer<void>();
    await pump(tester, onRefresh: () => done.future);
    await letGo(tester, await pull(tester, 130));
    await tester.pump(RefreshTokens.back);
    expect(offset(tester), 0);
    expect(done.isCompleted, isFalse);
    done.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('a second pull is ignored until the callback completes', (
    tester,
  ) async {
    final done = Completer<void>();
    var calls = 0;
    await pump(
      tester,
      onRefresh: () {
        calls++;
        return done.future;
      },
    );
    await pullAndRelease(tester, 130);
    expect(calls, 1);

    final g = await pull(tester, 130);
    expect(offset(tester), 0, reason: 'the page does not follow');
    await letGo(tester, g);
    await tester.pumpAndSettle();
    expect(calls, 1);

    done.complete();
    await tester.pump();
    await pullAndRelease(tester, 130);
    expect(calls, 2);
  });

  testWidgets('works over bouncing physics (negative pixels)', (tester) async {
    await pump(tester, parent: const BouncingScrollPhysics());
    // Bouncing physics already resists, so the finger travels further.
    await pullAndRelease(tester, 260);
    expect((quick, hard), (1, 0));
    await pullAndRelease(tester, 900);
    expect((quick, hard), (1, 1));
    await pullAndRelease(tester, 30);
    expect((quick, hard), (1, 1));
  });

  testWidgets('dragging back up shrinks the pull', (tester) async {
    await pump(tester, extra: const SizedBox(height: 1200));
    final g = await pull(tester, 120);
    final deep = offset(tester);
    await g.moveBy(const Offset(0, -60));
    await tester.pump();
    expect(offset(tester), lessThan(deep));
    await letGo(tester, g);
    await tester.pumpAndSettle();
  });

  testWidgets('scrolling the list and moves in other axes do not pull', (
    tester,
  ) async {
    await pump(
      tester,
      extra: SizedBox(
        height: 100,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: const [SizedBox(width: 2000)],
        ),
      ),
    );
    final h = await tester.startGesture(const Offset(100, 180));
    await h.moveBy(const Offset(-100, 0));
    await tester.pump();
    await h.moveBy(const Offset(100, 0));
    await h.up();
    await tester.pump();
    expect(offset(tester), 0);

    final state = tester.state<ScrollableState>(find.byType(Scrollable).first);
    state.position.jumpTo(0);
    await tester.pump();
    // Upward drag on short content overscrolls at the bottom: no pull.
    final g = await tester.startGesture(const Offset(100, 600));
    await g.moveBy(const Offset(0, -100));
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
    expect((quick, hard), (0, 0));
    expect(offset(tester), 0);
  });

  testWidgets('flows while pulling; still under reduced motion', (
    tester,
  ) async {
    RefreshWavePainter painter() =>
        tester
                .widget<CustomPaint>(
                  find.byWidgetPredicate(
                    (w) => w is CustomPaint && w.painter is RefreshWavePainter,
                  ),
                )
                .painter!
            as RefreshWavePainter;

    await pump(tester);
    var g = await pull(tester, 130);
    final before = painter().phase;
    await tester.pump(const Duration(seconds: 1));
    expect(painter().phase, isNot(before));
    expect(painter().waves, RefreshTokens.wavesQuick);
    await g.moveBy(const Offset(0, 100));
    await tester.pump();
    expect(painter().waves, RefreshTokens.wavesHard);
    expect(painter().hard, isTrue);
    await letGo(tester, g);
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox());
    await pump(tester, reduced: true);
    g = await pull(tester, 130);
    expect(painter().phase, 0);
    await tester.pump(const Duration(seconds: 1));
    expect(painter().phase, 0);
    await letGo(tester, g);
    await tester.pumpAndSettle();
    expect(offset(tester), 0);
    expect(quick, 1);
  });

  testWidgets('announces each text change once', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    final g = await pull(tester, 130);
    await tester.pump();
    var said = tester.takeAnnouncements().map((a) => a.message).toList();
    expect(said, [pullMore]);
    await g.moveBy(const Offset(0, 100));
    await tester.pump();
    said = tester.takeAnnouncements().map((a) => a.message).toList();
    expect(said, [release]);
    await g.moveBy(const Offset(0, 20));
    await tester.pump();
    expect(tester.takeAnnouncements(), isEmpty);
    await letGo(tester, g);
    await tester.pumpAndSettle();
    semantics.dispose();
  });

  testWidgets('says nothing without onHardRefresh', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, withHard: false);
    await pullAndRelease(tester, 320);
    expect(tester.takeAnnouncements(), isEmpty);
    semantics.dispose();
  });

  testWidgets('fits 320 dp at text scale 2.0, one line', (tester) async {
    await pump(tester, size: const Size(320, 568), textScale: 2);
    final g = await pull(tester, 130);
    expect(tester.takeException(), isNull);
    final text = tester.widget<Text>(find.text(pullMore));
    expect((text.maxLines, text.overflow), (1, TextOverflow.ellipsis));
    await g.moveBy(const Offset(0, 100));
    await tester.pump();
    expect(find.text(release), findsOneWidget);
    expect(tester.takeException(), isNull);
    await letGo(tester, g);
    await tester.pumpAndSettle();
  });

  test('the wave repaints only when something it draws changes', () {
    RefreshWavePainter make({
      Color color = Colors.teal,
      double amplitude = 2,
      double waves = 2,
      double phase = 0,
      double visibility = 1,
      bool hard = false,
    }) => RefreshWavePainter(
      color: color,
      amplitude: amplitude,
      waves: waves,
      phase: phase,
      visibility: visibility,
      hard: hard,
    );
    final base = make();
    expect(base.shouldRepaint(make()), isFalse);
    expect(base.shouldRepaint(make(color: Colors.red)), isTrue);
    expect(base.shouldRepaint(make(amplitude: 3)), isTrue);
    expect(base.shouldRepaint(make(waves: 3)), isTrue);
    expect(base.shouldRepaint(make(phase: 1)), isTrue);
    expect(base.shouldRepaint(make(visibility: .5)), isTrue);
    expect(base.shouldRepaint(make(hard: true)), isTrue);
  });
}
