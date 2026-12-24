import 'dart:async';

import 'package:fincy/widgets/month_wave.dart';
import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/features/auth/otp_page.dart';
import 'package:fincy/features/lock/app_lock.dart';
import 'package:fincy/platform/contract.g.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/widgets/first_run_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_host_api.dart';
import '../support/flow_harness.dart';
import '../support/shell_harness.dart';

const _phone = Size(390, 844);

/// The top of the highest input or button on the screen, the start of the
/// action block.
double _actionsTop(WidgetTester tester) {
  final tops = [
    for (final f in [find.byType(FincyButton), find.byType(TextField)])
      for (final e in f.evaluate())
        tester.getTopLeft(find.byWidget(e.widget)).dy,
  ];
  return tops.reduce((a, b) => a < b ? a : b);
}

double _lastButtonBottom(WidgetTester tester) => [
  for (final e in find.byType(FincyButton).evaluate())
    tester.getBottomLeft(find.byWidget(e.widget)).dy,
].reduce((a, b) => a > b ? a : b);

void _expectHeroAboveActions(WidgetTester tester) {
  final hero = find.byType(FirstRunHero).first;
  expect(hero, findsOneWidget);
  expect(
    tester.getBottomLeft(hero).dy,
    lessThanOrEqualTo(_actionsTop(tester)),
    reason: 'the hero sits above every input and button',
  );
  expect(tester.getTopLeft(hero).dy, lessThan(_phone.height * .4));
  expect(
    _lastButtonBottom(tester),
    greaterThan(_phone.height * .85),
    reason: 'the actions are anchored at the bottom',
  );
}

void main() {
  group('hero on top, actions at the bottom', () {
    final screens = <String, (AuthState, TargetPlatform)>{
      'name': (const Onboarding(OnboardingStep.name), TargetPlatform.android),
      'swipes': (
        const Onboarding(OnboardingStep.swipes),
        TargetPlatform.android,
      ),
      'sms': (const Onboarding(OnboardingStep.sms), TargetPlatform.android),
      'shortcuts': (
        const Onboarding(OnboardingStep.shortcuts),
        TargetPlatform.iOS,
      ),
      'notifications': (
        const Onboarding(OnboardingStep.notif),
        TargetPlatform.android,
      ),
      'lock': (const Locked(), TargetPlatform.android),
    };
    for (final MapEntry(:key, :value) in screens.entries) {
      shellTest(key, (tester) async {
        await pumpFlow(
          tester,
          initial: value.$1,
          platform: value.$2,
          authenticator: FakeAuthenticator(UnlockResult.failed),
        );
        _expectHeroAboveActions(tester);
        expect(tester.takeException(), isNull);
      });
    }

    shellTest('the code screen', (tester) async {
      final f = await pumpFlow(tester);
      await tester.enterText(find.byType(TextField), '9876543210');
      await tester.tap(find.widgetWithText(FincyButton, 'Get OTP'));
      await tester.pumpAndSettle();
      expect(find.byType(OtpPage), findsOneWidget);
      expect(find.byType(FirstRunSilkCard), findsOneWidget);
      _expectHeroAboveActions(tester);
      expect(f.signIn.sent, isNotEmpty);
    });

    for (final dark in [true, false]) {
      shellTest('the code screen fits 320 dp at text 2.0 (dark: $dark)', (
        tester,
      ) async {
        await pumpFlow(
          tester,
          dark: dark,
          size: const Size(320, 568),
          textScale: 2,
        );
        await tester.enterText(find.byType(TextField), '9876543210');
        await tester.ensureVisible(find.text('Get OTP'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FincyButton, 'Get OTP'));
        await tester.pumpAndSettle();
        expect(find.byType(OtpPage), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('tour fixes', () {
    shellTest('sign-in: headline, field, Get OTP under it, terms last', (
      tester,
    ) async {
      await pumpFlow(tester);
      final headline = tester.getBottomLeft(find.byType(FirstRunHero)).dy;
      final field = tester.getRect(find.byType(TextField));
      final otp = tester.getRect(find.widgetWithText(FincyButton, 'Get OTP'));
      final terms = tester.getRect(find.textContaining('By continuing'));
      expect(headline, lessThanOrEqualTo(field.top));
      // A full-width button under the field, not one squeezed beside it.
      expect(otp.top, greaterThanOrEqualTo(field.bottom));
      expect(otp.width, field.width);
      expect(terms.bottom, greaterThan(_phone.height * .85));
    });

    shellTest('Unlock shows its progress while the phone asks', (tester) async {
      final hold = _Hold();
      await pumpFlow(tester, initial: const Locked(), authenticator: hold);
      expect(
        tester
            .widget<FincyButton>(find.widgetWithText(FincyButton, 'Unlock'))
            .busy,
        isTrue,
      );
      hold.done.complete(UnlockResult.failed);
      await tester.pumpAndSettle();
      expect(find.text('Could not unlock. Try again.'), findsOneWidget);
    });
  });

  group('the keyboard', () {
    shellTest('keeps the name field in reach on a small phone', (tester) async {
      await pumpFlow(
        tester,
        initial: const Onboarding(OnboardingStep.name),
        size: const Size(320, 568),
        textScale: 2,
      );
      // As on a phone: the field has focus when the keyboard comes up.
      await tester.showKeyboard(find.byType(TextField));
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester.getBottomLeft(find.byType(TextField)).dy,
        lessThan(568 - 280),
      );
    });
  });

  group('import screens', () {
    FakeHostApi failing() => FakeHostApi(inbox: sampleInbox())
      ..failFromPage = 1
      ..pageError = PlatformException(code: 'query-failed');

    shellTest('the result shows the counts, not a bare title', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        host: FakeHostApi(inbox: sampleInbox()),
        smsGranted: null,
        importOnOpen: true,
        initialLocation: '/onboarding/import',
      );
      expect(find.text('Messages read'), findsOneWidget);
      expect(find.text('Payments found'), findsOneWidget);
      expect(find.text('Already saved'), findsOneWidget);
    });

    shellTest('a day picked on the result\'s wave says what was spent', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        host: FakeHostApi(inbox: sampleInbox()),
        smsGranted: null,
        importOnOpen: true,
        initialLocation: '/onboarding/import',
      );
      final wave = find.byType(MonthWave);
      await tester.ensureVisible(wave);
      await tester.pumpAndSettle();
      final box = tester.getRect(wave);
      // The first day of the month, at the wave's left end.
      await tester.tapAt(Offset(box.left + 2, box.center.dy));
      await tester.pumpAndSettle();
      expect(tester.widget<MonthWave>(wave).picked, 1);
      expect(
        tester.getSemantics(wave).value,
        allOf(startsWith('1 Dec'), contains('₹0')),
      );
      semantics.dispose();
    });

    shellTest('permission off lists what still works', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        host: FakeHostApi(permission: SmsPermissionStateMsg.denied),
        smsGranted: null,
        importOnOpen: true,
        initialLocation: '/onboarding/import',
      );
      expect(find.text('SMS access is off'), findsOneWidget);
      expect(find.text('Still works without SMS'), findsOneWidget);
      expect(find.text('Add payments yourself'), findsOneWidget);
    });

    shellTest('Try again shows a running state at once and re-announces '
        'a repeated failure', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        host: failing(),
        smsGranted: null,
        importOnOpen: true,
        initialLocation: '/onboarding/import',
      );
      expect(find.text('Reading stopped'), findsOneWidget);
      expect(find.textContaining("Still couldn't read"), findsNothing);

      await tester.tap(find.widgetWithText(FincyButton, 'Try again'));
      await tester.pump();
      // The very next frame: a spinner and the in-progress label.
      expect(find.text('Trying again'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        tester.widget<FincyButton>(find.byType(FincyButton).first).busy,
        isTrue,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Trying again'), findsOneWidget);

      // It fails again: the button is back and the failure is announced anew.
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Try again'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      final note = find.textContaining("Still couldn't read your messages · ");
      expect(note, findsOneWidget);
      final announced = find.ancestor(
        of: note,
        matching: find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.liveRegion == true,
        ),
      );
      expect(announced, findsOneWidget);

      // Another try runs the same way and announces its own failure.
      await tester.tap(find.widgetWithText(FincyButton, 'Try again'));
      await tester.pump();
      expect(find.text('Trying again'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining("Still couldn't read"), findsOneWidget);
    });

    shellTest('under reduced motion Try again changes its label, no spinner', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        host: failing(),
        smsGranted: null,
        importOnOpen: true,
        reducedMotion: true,
        initialLocation: '/onboarding/import',
      );
      await tester.tap(find.widgetWithText(FincyButton, 'Try again'));
      await tester.pump();
      expect(find.text('Trying again'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining("Still couldn't read"), findsOneWidget);
    });

    for (final dark in [true, false]) {
      shellTest('every import state fits 320 dp at text 2.0 (dark: $dark)', (
        tester,
      ) async {
        final engine = await openEngine(tester);
        await pumpApp(
          tester,
          engine,
          host: failing(),
          smsGranted: null,
          importOnOpen: true,
          dark: dark,
          size: const Size(320, 568),
          textScale: 2,
          initialLocation: '/onboarding/import',
        );
        await tester.tap(find.widgetWithText(FincyButton, 'Try again'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 2));
        await tester.pump(const Duration(seconds: 1));
        expect(find.textContaining("Still couldn't read"), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}

/// An authenticator that answers only when the test says so.
class _Hold extends FakeAuthenticator {
  final done = Completer<UnlockResult>();

  @override
  Future<UnlockResult> authenticate(String reason) => done.future;
}
