import 'dart:async';

import 'package:fincy/app/api/api_providers.dart';
import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/key_store.dart';
import 'package:fincy/features/auth/otp_page.dart';
import 'package:fincy/features/auth/sign_in_controller.dart';
import 'package:fincy/features/auth/sign_in_service.dart';
import 'package:fincy/features/splits/pending_people.dart';
import 'package:fincy_engine/fincy_engine.dart' show FincyEngine;
import 'package:fincy/widgets/fincy_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/flow_harness.dart' show FakeSignIn;
import '../../support/memory_key_store.dart';
import '../../support/profile_harness.dart';
import '../../support/shell_harness.dart';

Future<void> _seedPending(KeyStore keys) => PendingStore(keys, 'u1').write(
  const PendingState(
    members: [PendingMember(id: 'p-1', name: 'Kabir', phone: '1')],
  ),
);

class _Rig {
  _Rig(this.rig, this.signIn, this.engine, this.keys);
  final ProfileRig rig;
  final FakeSignIn signIn;
  final FincyEngine engine;
  final MemoryKeyStore keys;
}

/// Delete screen of a phone (or Truecaller-only) user whose reauth needs the
/// phone: the in-app re-verify opens.
Future<_Rig> _open(
  WidgetTester tester, {
  Map<String, Object?>? user,
  FakeSignIn? signIn,
  bool profileFails = false,
}) async {
  final rig = ProfileRig(FakeApi());
  if (user != null) rig.user = user;
  if (profileFails) rig.api.on('GET', '/v1/me', (_) => const FakeReply(500));
  rig.api.on('DELETE', '/v1/me', (_) => const FakeReply(204));
  rig.api.on('POST', '/v1/auth/logout', (_) => const FakeReply(204));
  final engine = await openEngine(tester, messages: sampleMessages);
  final keys = MemoryKeyStore();
  await _seedPending(keys);
  final fake = signIn ?? FakeSignIn();
  await rig.pump(
    tester,
    engine,
    location: '/settings/delete',
    reauth: FakeReauth(needsPhone: true),
    keys: keys,
    overrides: [signInServiceProvider.overrideWithValue(fake)],
  );
  return _Rig(rig, fake, engine, keys);
}

/// Whether the Send code button shows its progress.
bool _sendBusy(WidgetTester tester) => tester
    .widget<FincyButton>(find.widgetWithText(FincyButton, 'Send code'))
    .busy;

/// Opens the re-verify screen: it asks for the number and sends nothing yet.
Future<void> _openReverify(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('delete-account')));
  await tester.pumpAndSettle();
  final confirm = find.text('Verify and delete');
  await tester.ensureVisible(confirm);
  await tester.pumpAndSettle();
  await tester.tap(confirm);
  await tester.pumpAndSettle();
  await settleReal(tester);
  await tester.pumpAndSettle();
}

/// Types the account's number and asks for the code.
Future<void> _sendCode(
  WidgetTester tester, [
  String number = '9876543210',
]) async {
  await tester.enterText(find.byType(TextField), number);
  await tester.tap(find.text('Send code'));
  await tester.pumpAndSettle();
  await settleReal(tester);
  await tester.pumpAndSettle();
}

Future<void> _startDelete(WidgetTester tester) async {
  await _openReverify(tester);
  await _sendCode(tester);
}

Future<void> _type(WidgetTester tester, String code) async {
  await tester.enterText(find.byType(TextField), code);
  await tester.pumpAndSettle();
  await settleReal(tester);
  await tester.pumpAndSettle();
}

void main() {
  group('delete account: in-app phone re-verify', () {
    shellTest(
      'asks for the number (masked hint, nothing prefilled), then code',
      (tester) async {
        final r = await _open(tester);
        await _openReverify(tester);
        expect(find.byType(OtpPage), findsOneWidget);
        expect(find.text('Confirm it is you'), findsOneWidget);
        // The server's masked number is a hint only; the field starts empty.
        expect(
          find.text('The number on your account is +91 ••••• •3210.'),
          findsOneWidget,
        );
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          '',
        );
        expect(r.signIn.sent, isEmpty);
        await _sendCode(tester);
        expect(r.signIn.sent, ['+919876543210']);
        expect(find.text('Sent to +91 98765 43210'), findsOneWidget);
        expect(find.text('Change number'), findsOneWidget);
        await tester.tap(find.text('Change number'));
        await tester.pumpAndSettle();
        expect(find.text('Send code'), findsOneWidget);
        expect(r.rig.api.count('DELETE', '/v1/me'), 0);
      },
    );

    shellTest('shows progress while the code is being sent', (tester) async {
      final signIn = FakeSignIn()..holdSend = Completer<void>();
      final r = await _open(tester, signIn: signIn);
      await _openReverify(tester);
      await tester.enterText(find.byType(TextField), '9876543210');
      await tester.tap(find.text('Send code'));
      await tester.pump();
      expect(_sendBusy(tester), isTrue);
      signIn.holdSend!.complete();
      await tester.pumpAndSettle();
      expect(r.signIn.sent, ['+919876543210']);
      expect(find.text('Send code'), findsNothing, reason: 'on the code now');
    });

    shellTest('a number that is not 10 digits is refused before sending', (
      tester,
    ) async {
      final r = await _open(tester);
      await _openReverify(tester);
      await _sendCode(tester, '12345');
      expect(r.signIn.sent, isEmpty);
      expect(find.text('Send code'), findsOneWidget);
      expect(find.text('Enter a 10-digit mobile number.'), findsOneWidget);
    });

    shellTest('code to the typed number, then the delete goes through', (
      tester,
    ) async {
      final r = await _open(tester);
      await _startDelete(tester);
      expect(r.signIn.sent, ['+919876543210']);
      // Nothing signed out yet: pending people are still on the phone.
      expect(r.rig.api.count('POST', '/v1/auth/logout'), 0);
      expect((await PendingStore(r.keys, 'u1').read()).members, isNotEmpty);

      await _type(tester, '123456');
      expect(r.signIn.confirmed, ['123456']);
      // No session was exchanged; the token goes to the delete.
      expect(r.rig.api.count('POST', '/v1/auth/firebase'), 0);
      final delete = r.rig.api.requests.firstWhere((x) => x.method == 'DELETE');
      expect(delete.body, {'recentIdToken': 'id-token'});
      await settleReal(tester);
      expect(containerOf(tester).read(authStateProvider), isA<SignedOut>());
      // The Firebase user the re-verify made does not stay signed in.
      expect(r.signIn.signOuts, greaterThan(0));
    });

    shellTest('a code read from the SMS verifies by itself', (tester) async {
      final r = await _open(tester);
      await _startDelete(tester);
      r.signIn.autoVerify!(const SignInResult.firebase('auto-token'));
      await tester.pumpAndSettle();
      await settleReal(tester);
      final delete = r.rig.api.requests.firstWhere((x) => x.method == 'DELETE');
      expect(delete.body, {'recentIdToken': 'auto-token'});
    });

    shellTest('a wrong code stays on the screen and deletes nothing', (
      tester,
    ) async {
      final r = await _open(
        tester,
        signIn: FakeSignIn()
          ..fail['confirm'] = const SignInFailure(
            SignInFailureKind.invalidCode,
          ),
      );
      await _startDelete(tester);
      await _type(tester, '000000');
      expect(find.byType(OtpPage), findsOneWidget);
      expect(
        find.text('That code is not right. Check it and try again.'),
        findsOneWidget,
      );
      expect(r.rig.api.count('DELETE', '/v1/me'), 0);
    });

    shellTest('a new code goes to the same number', (tester) async {
      final r = await _open(tester);
      await _startDelete(tester);
      await tester.pump(const Duration(seconds: 31));
      await tester.tap(find.text('Resend code'));
      await tester.pumpAndSettle();
      expect(r.signIn.sent, ['+919876543210', '+919876543210']);
    });

    shellTest('going back cancels: nothing deleted, still signed in', (
      tester,
    ) async {
      final r = await _open(tester);
      await _startDelete(tester);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(OtpPage), findsNothing);
      expect(
        find.text('Confirm your phone number to delete the account.'),
        findsOneWidget,
      );
      expect(r.rig.api.count('DELETE', '/v1/me'), 0);
      expect(containerOf(tester).read(authStateProvider), isA<Ready>());
      expect((await PendingStore(r.keys, 'u1').read()).members, isNotEmpty);
      // The button works again.
      await _openReverify(tester);
      expect(find.byType(OtpPage), findsOneWidget);
      // A second visit starts at the number field again.
      expect(find.text('Send code'), findsOneWidget);
    });

    shellTest('the server refusing the fresh token keeps everything', (
      tester,
    ) async {
      final r = await _open(tester);
      r.rig.api.on('DELETE', '/v1/me', (_) => const FakeReply(403));
      await _startDelete(tester);
      await _type(tester, '123456');
      expect(find.text('That did not work. Try again.'), findsOneWidget);
      // The verify-only Firebase sign-in is ended even though delete failed.
      expect(r.signIn.signOuts, greaterThan(0));
      expect(containerOf(tester).read(authStateProvider), isA<Ready>());
      expect((await PendingStore(r.keys, 'u1').read()).members, isNotEmpty);
    });

    shellTest('a send failure shows its message', (tester) async {
      await _open(
        tester,
        signIn: FakeSignIn()
          ..fail['send'] = const SignInFailure(SignInFailureKind.network),
      );
      await _startDelete(tester);
      expect(find.byType(OtpPage), findsOneWidget);
      expect(find.textContaining('connection'), findsOneWidget);
    });

    shellTest('a profile that will not load still lets the user type', (
      tester,
    ) async {
      final r = await _open(tester, profileFails: true);
      await _openReverify(tester);
      expect(
        find.textContaining('The number on your account is'),
        findsNothing,
      );
      await _sendCode(tester);
      expect(r.signIn.sent, ['+919876543210']);
    });

    shellTest('fits at 320 px, 2.0 text scale', (tester) async {
      await _open(tester);
      tester.view.physicalSize = const Size(320, 640);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await _openReverify(tester);
      expect(find.byType(OtpPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('re-verify controller', () {
    ProviderContainer open(FakeSignIn signIn) {
      final api = FakeApi()
        ..on('GET', '/v1/me', (_) => FakeReply(200, userJson()));
      final c = ProviderContainer(
        overrides: [
          signInServiceProvider.overrideWithValue(signIn),
          apiClientProvider.overrideWithValue(
            ApiHarness(api, session: oldSession).client,
          ),
          initialAuthStateProvider.overrideWithValue(const Ready()),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('sends to the typed number with +91, never to the profile', () async {
      final signIn = FakeSignIn();
      await open(
        signIn,
      ).read(reverifyControllerProvider.notifier).sendOtp('9876543210');
      expect(signIn.sent, ['+919876543210']);
    });

    test('a short or non-Indian-mobile number sends nothing', () async {
      final signIn = FakeSignIn();
      final c = open(signIn);
      final controller = c.read(reverifyControllerProvider.notifier);
      await controller.sendOtp('12345');
      await controller.sendOtp('1234567890');
      expect(signIn.sent, isEmpty);
      expect(
        c.read(reverifyControllerProvider).error,
        SignInFailureKind.invalidPhone,
      );
    });

    test('a result without an ID token fails instead of verifying', () async {
      final signIn = FakeSignIn()
        ..result = const SignInResult.truecaller(
          authorizationCode: 'c',
          codeVerifier: 'v',
        );
      final c = open(signIn);
      final controller = c.read(reverifyControllerProvider.notifier);
      await controller.sendOtp('9876543210');
      await controller.confirm('123456');
      final state = c.read(reverifyControllerProvider);
      expect(state.verifiedToken, isNull);
      expect(state.error, SignInFailureKind.failed);
    });
  });
}
