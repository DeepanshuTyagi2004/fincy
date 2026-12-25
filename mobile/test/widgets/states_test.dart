import 'package:fincy/app/api/api_exception.dart';
import 'package:fincy/app/theme/frame_tokens.dart';
import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/widgets/fincy_scaffold.dart';
import 'package:fincy/widgets/fincy_wave.dart';
import 'package:fincy/widgets/states.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

void main() {
  testWidgets('LoadingState shows the wave and its message', (tester) async {
    await pumpFincy(
      tester,
      const Scaffold(body: LoadingState(message: 'Reading messages')),
      settle: false,
    );
    await tester.pump();
    expect(find.text('Reading messages'), findsOneWidget);
    expect(find.byType(FincyWave), findsOneWidget);
  });

  testWidgets('LoadingState under reduced motion shows only the message', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      const Scaffold(body: LoadingState(message: 'Reading messages')),
      disableAnimations: true,
    );
    expect(find.byType(FincyWave), findsNothing);
    expect(find.text('Reading messages'), findsOneWidget);
    expect(isStill(tester), isTrue);
  });

  testWidgets('a slot shorter than the padding lays out without error', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      const Scaffold(
        body: Column(
          children: [
            SizedBox(
              height: 30,
              child: EmptyState(title: 'Empty', message: 'Nothing here.'),
            ),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Empty'), findsOneWidget);
  });

  testWidgets('an unbounded height lays out without error', (tester) async {
    await pumpFincy(
      tester,
      const Scaffold(
        body: SingleChildScrollView(
          child: EmptyState(title: 'Empty', message: 'Nothing.'),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Empty'), findsOneWidget);
  });

  testWidgets('a flush EmptyState adds no margin of its own', (tester) async {
    for (final flush in [false, true]) {
      await pumpFincy(
        tester,
        Scaffold(
          body: EmptyState(title: 'Nothing', message: 'Words', flush: flush),
        ),
      );
      expect(
        tester.getTopLeft(find.text('Words')).dx,
        flush ? 0 : Space.screen,
      );
    }
  });

  testWidgets('EmptyState with and without an action', (tester) async {
    var taps = 0;
    await pumpFincy(
      tester,
      Scaffold(
        body: EmptyState(
          title: 'No transactions yet',
          message: 'They appear here as bank messages arrive.',
          actionLabel: 'Add expense',
          onAction: () => taps++,
        ),
      ),
    );
    expect(find.text('No transactions yet'), findsOneWidget);
    await tester.tap(find.text('Add expense'));
    expect(taps, 1);

    await pumpFincy(
      tester,
      const Scaffold(
        body: EmptyState(
          title: 'Nothing here',
          message: 'Check back later.',
          icon: Icons.savings_outlined,
        ),
      ),
    );
    expect(find.byType(ElevatedButton), findsNothing);
    expect(find.text('Add expense'), findsNothing);
    expect(find.byIcon(Icons.savings_outlined), findsOneWidget);
  });

  testWidgets('ErrorState offers its retry', (tester) async {
    var taps = 0;
    await pumpFincy(
      tester,
      Scaffold(
        body: ErrorState(
          title: 'Could not read messages',
          message: 'Try again in a moment.',
          actionLabel: 'Try again',
          onAction: () => taps++,
        ),
      ),
    );
    expect(find.text('Could not read messages'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(taps, 1);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('ErrorState with a secondary action (text $scale)', (
      tester,
    ) async {
      var retries = 0;
      var others = 0;
      await pumpFincy(
        tester,
        Scaffold(
          body: ErrorState(
            title: 'Cannot unlock',
            message: 'Try again.',
            actionLabel: 'Try again',
            onAction: () => retries++,
            secondaryLabel: 'Start fresh',
            onSecondary: () => others++,
          ),
        ),
        textScale: scale,
      );
      final retry = tester.getTopLeft(find.text('Try again').last);
      final other = tester.getTopLeft(find.text('Start fresh'));
      // Stacked at every text size, the main action first.
      expect(retry.dy, lessThan(other.dy));
      await tester.tap(find.text('Start fresh'));
      await tester.tap(find.text('Try again').last);
      expect([retries, others], [1, 1]);
    });
  }

  testWidgets('PermissionState offers its grant action', (tester) async {
    var taps = 0;
    await pumpFincy(
      tester,
      Scaffold(
        body: PermissionState(
          title: 'SMS access is off',
          message: 'Allow it to read bank messages on this phone.',
          actionLabel: 'Allow SMS access',
          onAction: () => taps++,
        ),
      ),
    );
    expect(find.text('SMS access is off'), findsOneWidget);
    await tester.tap(find.text('Allow SMS access'));
    expect(taps, 1);
  });

  testWidgets('a full screen is a poster: words on top, buttons at the foot', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      const Scaffold(
        body: EmptyState(
          title: 'Nothing spent yet',
          message: 'Your next payment shows up here by itself.',
          actionLabel: 'Add a payment',
          onAction: _noop,
        ),
      ),
    );
    final title = tester.getRect(find.text('Nothing spent yet'));
    expect(title.left, Space.screen);
    expect(title.top, lessThan(200));
    expect(tester.getRect(find.byType(FincyButton)).bottom, 844 - Space.s24);
    expect(
      tester.widget<Text>(find.text('Nothing spent yet')).style!.fontSize,
      FrameTokens.posterSize,
    );
  });

  testWidgets('buttons clear the floating nav bar', (tester) async {
    await pumpFincy(
      tester,
      const FincyScaffold(
        body: EmptyState(
          title: 'Empty',
          message: 'Nothing.',
          actionLabel: 'Add',
          onAction: _noop,
        ),
        bottomNav: SizedBox(height: 80, width: double.infinity),
      ),
    );
    expect(tester.getRect(find.byType(FincyButton)).bottom, 844 - 80);
  });

  for (final dark in [true, false]) {
    testWidgets('every state fits at 2.0 / 320x568 / notch (dark: $dark)', (
      tester,
    ) async {
      final states = <Widget>[
        // Deliberately non-const: covers the constructor line itself.
        LoadingState(message: 'Reading messages from your inbox'.toString()),
        const EmptyState(
          title: 'No transactions yet for this month so far',
          message: 'They appear here as bank messages arrive on this phone.',
          actionLabel: 'Add expense',
          onAction: _noop,
        ),
        const ErrorState(
          title: 'Could not read your messages',
          message: 'Something went wrong while reading. Try again in a moment.',
          actionLabel: 'Try again',
          onAction: _noop,
        ),
        const PermissionState(
          title: 'SMS access is off',
          message: 'Allow it so Fincy can read bank messages on this phone.',
          actionLabel: 'Allow SMS access',
          onAction: _noop,
        ),
        const ReadingState(),
        const OfflineState(onRetry: _noop),
        const UnreachableState(onRetry: _noop),
      ];
      for (final state in states) {
        await pumpFincy(
          tester,
          Scaffold(body: state),
          dark: dark,
          textScale: 2,
          size: smallPhone,
          padding: notch,
          settle: false,
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
    });
  }

  group('network states', () {
    Future<int> retries(WidgetTester tester, Object error) async {
      var n = 0;
      await pumpFincy(
        tester,
        Scaffold(
          body: networkErrorStateFor(
            error,
            onRetry: () => n++,
            fallbackTitle: 'Could not load',
            fallbackMessage: 'Something went wrong.',
          ),
        ),
      );
      await tester.tap(find.text('Try again'));
      return n;
    }

    testWidgets('offline shows No internet', (tester) async {
      expect(await retries(tester, const ApiException.offline()), 1);
      expect(find.text('No internet'), findsOneWidget);
      expect(
        find.text('Connect to the internet and try again.'),
        findsOneWidget,
      );
      expect(find.text("Can't reach Fincy"), findsNothing);
    });

    testWidgets("a timeout and a 500 show Can't reach Fincy", (tester) async {
      for (final e in const [ApiException.unreachable(), ApiException(500)]) {
        expect(await retries(tester, e), 1);
        expect(find.text("Can't reach Fincy"), findsOneWidget);
        expect(
          find.text(
            "Fincy's servers aren't answering. Try again in a little while.",
          ),
          findsOneWidget,
        );
        expect(find.text('No internet'), findsNothing);
      }
    });

    testWidgets("anything else falls back to the caller's words", (
      tester,
    ) async {
      for (final e in [const ApiException(401), StateError('x')]) {
        expect(await retries(tester, e), 1);
        expect(find.text('Could not load'), findsOneWidget);
        expect(find.text('No internet'), findsNothing);
        expect(find.text("Can't reach Fincy"), findsNothing);
      }
    });

    testWidgets('ReadingState explains the wait', (tester) async {
      await pumpFincy(tester, Scaffold(body: ReadingState(key: UniqueKey())));
      expect(find.text('Reading your messages'), findsOneWidget);
      expect(
        find.text('Totals appear when Fincy has read them all.'),
        findsOneWidget,
      );
    });
  });
}

void _noop() {}
