import 'dart:async';

import 'package:fincy/features/inbox/inbox_store.dart';
import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/features/splits/url_opener.dart';
import 'package:fincy/features/premium/terms_page.dart';
import 'package:fincy/app/fincy_config.dart';
import 'package:fincy/app/ledger_writes.dart';
import 'package:fincy/app/onboarding_flag.dart';
import 'package:fincy/features/auth/otp_page.dart';
import 'package:fincy/features/auth/sign_in_controller.dart';
import 'package:fincy/features/auth/sign_in_page.dart';
import 'package:fincy/features/auth/sign_in_service.dart';
import 'package:fincy/features/home/home_page.dart';
import 'package:fincy/features/lock/app_lock.dart';
import 'package:fincy/features/onboarding/name_page.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/splits/pending_people.dart';
import 'package:fincy_engine/fincy_engine.dart' show FincyEngine;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';
import '../support/flow_harness.dart';
import '../support/memory_key_store.dart';
import '../support/profile_harness.dart' show settleReal;
import '../support/shell_harness.dart';

final _phone = find.byType(TextField);

/// A sign-in button by its label.
Finder _button(String label) =>
    find.byWidgetPredicate((w) => w is FincyButton && w.label == label);

/// The backend answers this phone's next sign-in as an existing account.
void _returning(FlowApp f) => f.api.on(
  'POST',
  '/v1/auth/firebase',
  (_) => FakeReply(200, signInReply(isNew: false)),
);

Future<void> _sendOtp(
  WidgetTester tester, [
  String number = '9876543210',
]) async {
  await tester.enterText(_phone, number);
  await tester.tap(_button('Get OTP'));
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String code) async {
  await tester.enterText(find.byType(TextField), code);
  await tester.pumpAndSettle();
}

/// Holds the owner read until [gate] completes.
class _SlowOwner extends MemoryKeyStore {
  Completer<void>? gate;

  @override
  Future<List<int>?> read(String name) async {
    if (name == 'data_owner') await gate?.future;
    return super.read(name);
  }
}

class _OwnerUnreadable extends MemoryKeyStore {
  bool broken = true;

  @override
  Future<List<int>?> read(String name) => broken && name == 'data_owner'
      ? throw StateError('keystore')
      : super.read(name);
}

class _OwnerUnwritable extends MemoryKeyStore {
  bool broken = false;

  @override
  Future<void> write(String name, List<int> value) =>
      broken && name == 'data_owner'
      ? throw StateError('keystore')
      : super.write(name, value);
}

class _MarkUnwritable extends MemoryKeyStore {
  @override
  Future<void> write(String name, List<int> value) => name == 'wipe_mark'
      ? throw StateError('keystore')
      : super.write(name, value);
}

class _Shown extends DataClearedNotice {
  @override
  bool build() => true;
}

void main() {
  group('sign-in screen', () {
    shellTest('offers phone and Google; no Truecaller or Apple on Android', (
      tester,
    ) async {
      await pumpFlow(tester);
      expect(find.byType(SignInPage), findsOneWidget);
      expect(find.text('Split it without the maths.'), findsOneWidget);
      expect(_button('Continue with Google'), findsOneWidget);
      expect(_button('Get OTP'), findsOneWidget);
      expect(_button('One-tap login'), findsNothing);
      expect(_button('Continue with Apple'), findsNothing);
    });

    shellTest('Terms and Privacy policy open, signed out', (tester) async {
      final opened = <Uri>[];
      var ok = true;
      final f = await pumpFlow(
        tester,
        overrides: [
          urlOpenerProvider.overrideWithValue((uri) async {
            if (!ok) throw StateError('no browser');
            opened.add(uri);
            return true;
          }),
        ],
      );
      await tester.tapOnText(find.textRange.ofSubstring('Terms'));
      await tester.pumpAndSettle();
      expect(find.byType(TermsPage), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tapOnText(find.textRange.ofSubstring('Privacy policy'));
      await tester.pumpAndSettle();
      expect(opened, [Uri.parse(FincyConfig.privacyUrl)]);
      ok = false;
      await tester.tapOnText(find.textRange.ofSubstring('Privacy policy'));
      await tester.pump();
      expect(find.text('Could not open the link.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(f.auth, isA<SignedOut>());
    });

    shellTest('Apple shows on iPhone, Truecaller when the device can', (
      tester,
    ) async {
      final fake = FakeSignIn()..truecallerOk = true;
      await pumpFlow(tester, platform: TargetPlatform.iOS, signIn: fake);
      expect(_button('Continue with Apple'), findsOneWidget);
      expect(_button('One-tap login'), findsOneWidget);
    });

    shellTest(
      'the SIM hint fills the number; a short or failing hint does not',
      (tester) async {
        var fake = FakeSignIn()..hint = '+91 98765 43210';
        await pumpFlow(tester, signIn: fake);
        expect(find.text('9876543210'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());

        fake = FakeSignIn()..hint = '12345';
        await pumpFlow(tester, signIn: fake);
        expect(find.text('12345'), findsNothing);
        await tester.pumpWidget(const SizedBox());

        fake = FakeSignIn()
          ..hintThrows = true
          ..availabilityThrows = true;
        await pumpFlow(tester, signIn: fake);
        expect(find.byType(SignInPage), findsOneWidget);
        expect(_button('One-tap login'), findsNothing);
      },
    );

    shellTest('a short number shows an error and sends nothing', (
      tester,
    ) async {
      final f = await pumpFlow(tester);
      await _sendOtp(tester, '12345');
      expect(find.text('Enter a 10-digit mobile number.'), findsOneWidget);
      expect(f.signIn.sent, isEmpty);
    });

    for (final (kind, text) in [
      (SignInFailureKind.network, 'No connection'),
      (SignInFailureKind.tooManyAttempts, 'Too many attempts'),
      (SignInFailureKind.unavailable, 'not available on this phone'),
      (SignInFailureKind.invalidPhone, 'Enter a 10-digit'),
      (SignInFailureKind.invalidCode, 'not right'),
      (SignInFailureKind.identityConflict, 'already linked to another Fincy'),
      (SignInFailureKind.providerUnavailable, 'not working right now'),
      (SignInFailureKind.failed, 'Sign-in did not work'),
    ]) {
      shellTest('a failed send shows the $kind message', (tester) async {
        final f = await pumpFlow(tester);
        f.signIn.fail['send'] = SignInFailure(kind);
        await _sendOtp(tester);
        expect(find.textContaining(text), findsOneWidget);
        expect(find.byType(SignInPage), findsOneWidget);
      });
    }

    shellTest('a cancelled Google sheet shows no error', (tester) async {
      final f = await pumpFlow(tester);
      f.signIn.fail['google'] = const SignInFailure(
        SignInFailureKind.cancelled,
      );
      await tester.tap(_button('Continue with Google'));
      await tester.pumpAndSettle();
      expect(find.textContaining('did not work'), findsNothing);
      expect(f.auth, isA<SignedOut>());
    });

    shellTest('Google signs in with a Firebase token; new user to the name', (
      tester,
    ) async {
      final f = await pumpFlow(tester);
      await tester.tap(_button('Continue with Google'));
      await tester.pumpAndSettle();
      final sent = f.api.requests.firstWhere(
        (r) => r.path == '/v1/auth/firebase',
      );
      expect(sent.body, {
        'idToken': 'id-token',
        'deviceId': isA<String>(),
        'devicePlatform': 'android',
      });
      expect(f.auth, isA<Onboarding>());
      expect(find.byType(NamePage), findsOneWidget);
      expect(find.text('Asha'), findsOneWidget);
    });

    shellTest('Apple on iPhone sends devicePlatform ios', (tester) async {
      final f = await pumpFlow(tester, platform: TargetPlatform.iOS);
      await tester.tap(_button('Continue with Apple'));
      await tester.pumpAndSettle();
      final sent = f.api.requests.firstWhere(
        (r) => r.path == '/v1/auth/firebase',
      );
      expect((sent.body! as Map)['devicePlatform'], 'ios');
    });

    shellTest('picking a number from the hint goes on with Truecaller', (
      tester,
    ) async {
      final fake = FakeSignIn()
        ..truecallerOk = true
        ..hint = '+91 98765 43210';
      final f = await pumpFlow(tester, signIn: fake);
      await tester.pumpAndSettle();
      expect(
        f.api.requests.where((r) => r.path == '/v1/auth/truecaller'),
        hasLength(1),
      );
      expect(find.byType(NamePage), findsOneWidget);
    });

    shellTest('closing the hint picker leaves the one-tap button', (
      tester,
    ) async {
      final fake = FakeSignIn()..truecallerOk = true;
      final f = await pumpFlow(tester, signIn: fake);
      expect(fake.calls, 0);
      expect(
        f.api.requests.where((r) => r.path == '/v1/auth/truecaller'),
        isEmpty,
      );
      expect(_button('One-tap login'), findsOneWidget);
      expect(find.byType(SignInPage), findsOneWidget);
    });

    shellTest('a hinted number with no Truecaller only fills the field', (
      tester,
    ) async {
      final fake = FakeSignIn()..hint = '+91 98765 43210';
      await pumpFlow(tester, signIn: fake);
      expect(fake.calls, 0);
      expect(find.text('9876543210'), findsOneWidget);
    });

    shellTest('every way to sign in shows its full name, one under the other', (
      tester,
    ) async {
      final fake = FakeSignIn()..truecallerOk = true;
      await pumpFlow(tester, signIn: fake);
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(
        tester.getCenter(_button('Continue with Google')).dy,
        greaterThan(tester.getCenter(_button('One-tap login')).dy),
      );
    });

    for (final dark in [true, false]) {
      for (final size in [const Size(360, 780), const Size(320, 568)]) {
        shellTest('with one-tap the hero needs no scrolling '
            '(${size.width.toInt()}x${size.height.toInt()}, '
            '${dark ? 'dark' : 'light'})', (tester) async {
          final fake = FakeSignIn()..truecallerOk = true;
          await pumpFlow(tester, signIn: fake, size: size, dark: dark);
          if (size.height >= 780) {
            for (final s in tester.stateList<ScrollableState>(
              find.byType(Scrollable),
            )) {
              expect(s.position.maxScrollExtent, 0);
            }
          }
          expect(tester.takeException(), isNull);
        });
      }
    }

    shellTest('Truecaller sends the code and verifier', (tester) async {
      final fake = FakeSignIn()..truecallerOk = true;
      final f = await pumpFlow(tester, signIn: fake);
      await tester.tap(_button('One-tap login'));
      await tester.pumpAndSettle();
      final sent = f.api.requests.firstWhere(
        (r) => r.path == '/v1/auth/truecaller',
      );
      expect((sent.body! as Map)['authorizationCode'], 'code');
      expect((sent.body! as Map)['codeVerifier'], 'verifier');
      expect(find.byType(NamePage), findsOneWidget);
    });

    shellTest('the server name wins over the provider name', (tester) async {
      final f = await pumpFlow(tester);
      f.api.on(
        'POST',
        '/v1/auth/firebase',
        (_) => FakeReply(200, signInReply(name: 'Asha K', isNew: false)),
      );
      await tester.tap(_button('Continue with Google'));
      await tester.pumpAndSettle();
      expect(find.text('Asha K'), findsOneWidget);
    });

    shellTest('with the lock on, a sign-in lands on the lock, not Home', (
      tester,
    ) async {
      final f = await pumpFlow(
        tester,
        authenticator: FakeAuthenticator(UnlockResult.failed),
        overrides: [initialAppLockProvider.overrideWithValue(true)],
      );
      await markOnboarded(f.keys);
      _returning(f);
      await tester.tap(_button('Continue with Google'));
      await tester.pumpAndSettle();
      expect(f.auth, isA<Locked>());
    });

    shellTest('a returning user with a finished first run goes to Home', (
      tester,
    ) async {
      final f = await pumpFlow(tester);
      await markOnboarded(f.keys);
      _returning(f);
      await tester.tap(_button('Continue with Google'));
      await tester.pumpAndSettle();
      expect(f.auth, isA<Ready>());
      expect(find.byType(HomePage), findsOneWidget);
    });

    shellTest('a new account gets the first-run steps, flag or not', (
      tester,
    ) async {
      final f = await pumpFlow(tester);
      // An earlier account on this phone finished its first run.
      await markOnboarded(f.keys);
      await tester.tap(_button('Continue with Google'));
      await tester.pumpAndSettle();
      expect(f.auth, isA<Onboarding>());
      expect((f.auth as Onboarding).step, OnboardingStep.name);
      expect(find.byType(NamePage), findsOneWidget);
      expect(await readOnboarded(f.keys), isFalse);
    });

    shellTest('an existing account on a phone with no flag does the steps', (
      tester,
    ) async {
      final f = await pumpFlow(tester);
      _returning(f);
      await tester.tap(_button('Continue with Google'));
      await tester.pumpAndSettle();
      expect(f.auth, isA<Onboarding>());
    });

    group('another account on the same phone', () {
      Map<String, Object?> reply(String id) => {
        ...signInReply(isNew: false),
        'user': {'id': id, 'name': ''},
      };

      /// A signs in, has data, is signed out by force; then [next] signs in.
      Future<(FlowApp, FincyEngine)> run(
        WidgetTester tester,
        String next,
      ) async {
        final f = await pumpFlow(tester);
        final engine = f.container.read(engineProvider);
        f.api.on(
          'POST',
          '/v1/auth/firebase',
          (_) => FakeReply(200, reply('uA')),
        );
        await tester.tap(_button('Continue with Google'));
        await tester.pumpAndSettle();
        await markOnboarded(f.keys);
        await tester.runAsync(() async {
          await engine.ingest(sampleMessages);
          await engine.setBudget(monthlyPaise: 100000);
          await engine.upsertRule('zomato', 'food');
        });
        await PendingStore(f.keys, 'uA').write(
          const PendingState(
            members: [PendingMember(id: 'p-1', name: 'Kabir', phone: '1')],
          ),
        );
        await f.keys.write('entitlement_token', [1, 2, 3]);
        await f.keys.write('entitlement_user', 'uA'.codeUnits);
        // The session expired: a forced sign-out keeps the data.
        f.container.read(authStateProvider.notifier).signOut();
        await tester.pumpAndSettle();
        f.api.on(
          'POST',
          '/v1/auth/firebase',
          (_) => FakeReply(200, reply(next)),
        );
        await tester.tap(_button('Continue with Google'));
        await tester.pumpAndSettle();
        await settleReal(tester);
        return (f, engine);
      }

      shellTest('user B: A\'s data is gone before B enters', (tester) async {
        final (f, engine) = await run(tester, 'uB');
        expect(
          await tester.runAsync(() => engine.watchLedger().first) as List,
          isEmpty,
        );
        expect(await tester.runAsync(engine.budgets), isEmpty);
        expect(await tester.runAsync(engine.rules), isEmpty);
        expect((await PendingStore(f.keys, 'uA').read()).members, isEmpty);
        expect(await f.keys.read('entitlement_token'), isEmpty);
        expect(await f.keys.read('entitlement_user'), isEmpty);
        expect(await readOnboarded(f.keys), isFalse);
        expect(f.container.read(dataClearedNoticeProvider), isTrue);
        expect(f.auth, isA<Onboarding>());
        expect(String.fromCharCodes((await f.keys.read('data_owner'))!), 'uB');
        // The wipe stopped every read; the sign-in lets B's write again.
        final mayWrite = await ledgerWriteGuard(f.keys);
        expect(await mayWrite(), isTrue);
      });

      shellTest('user A again: the data stays', (tester) async {
        final (f, engine) = await run(tester, 'uA');
        expect(
          await tester.runAsync(() => engine.watchLedger().first) as List,
          isNotEmpty,
        );
        expect(await tester.runAsync(engine.budgets), isNotEmpty);
        expect(await tester.runAsync(engine.rules), isNotEmpty);
        expect((await PendingStore(f.keys, 'uA').read()).members, isNotEmpty);
        expect(f.container.read(dataClearedNoticeProvider), isFalse);
        expect(f.auth, isA<Ready>());
      });

      for (final (next, kept) in [('uA', 1), ('uB', 0)]) {
        shellTest('the inbox after $next signs in holds $kept of A\'s', (
          tester,
        ) async {
          final f = await pumpFlow(tester);
          Future<void> signIn(String id) async {
            f.api.on(
              'POST',
              '/v1/auth/firebase',
              (_) => FakeReply(200, reply(id)),
            );
            await tester.tap(_button('Continue with Google'));
            await tester.pumpAndSettle();
            await settleReal(tester);
          }

          await signIn('uA');
          f.container
              .read(inboxProvider.notifier)
              .add(
                kind: InboxKind.split,
                at: DateTime.utc(2026, 12, 9),
                title: 'Kabir paid you back',
                body: '',
              );
          // The session expired: a forced sign-out keeps the data.
          f.container.read(authStateProvider.notifier).signOut();
          await tester.pumpAndSettle();
          await signIn(next);
          expect(f.container.read(inboxProvider), hasLength(kept));
        });
      }

      shellTest('a wipe that fails keeps B out', (tester) async {
        final f = await pumpFlow(tester);
        await f.keys.write('data_owner', 'uA'.codeUnits);
        final engine = f.container.read(engineProvider);
        await tester.runAsync(() => engine.ingest(sampleMessages));
        await tester.runAsync(engine.close);
        f.api.on(
          'POST',
          '/v1/auth/firebase',
          (_) => FakeReply(200, reply('uB')),
        );
        await tester.tap(_button('Continue with Google'));
        await tester.pumpAndSettle();
        await settleReal(tester);
        expect(f.auth, isA<SignedOut>());
        expect(find.textContaining('Sign-in did not work'), findsOneWidget);
      });

      for (final (next, kept) in [('uA', true), ('uB', false)]) {
        shellTest('an unreadable owner: no wipe, error, retry ($next)', (
          tester,
        ) async {
          final keys = _OwnerUnreadable();
          await keys.write('data_owner', 'uA'.codeUnits);
          final f = await pumpFlow(tester, keys: keys);
          final engine = f.container.read(engineProvider);
          await tester.runAsync(() => engine.ingest(sampleMessages));
          f.api.on(
            'POST',
            '/v1/auth/firebase',
            (_) => FakeReply(200, reply(next)),
          );
          await tester.tap(_button('Continue with Google'));
          await tester.pumpAndSettle();
          await settleReal(tester);
          expect(f.auth, isA<SignedOut>());
          expect(
            find.text("Couldn't check this phone's data. Try again."),
            findsOneWidget,
          );
          Future<bool> hasLedger() async =>
              (await tester.runAsync(() => engine.watchLedger().first) as List)
                  .isNotEmpty;
          expect(await hasLedger(), isTrue);
          // No session is left behind: a restart must not enter unchecked.
          expect(
            await tester.runAsync(
              () => keys.read('session').then((b) => b ?? const <int>[]),
            ),
            isEmpty,
          );
          keys.broken = false;
          await tester.tap(_button('Continue with Google'));
          await tester.pumpAndSettle();
          await settleReal(tester);
          expect(f.auth, isNot(isA<SignedOut>()));
          expect(await hasLedger(), kept);
        });
      }

      shellTest('a new owner that cannot be stored keeps B out', (
        tester,
      ) async {
        final keys = _OwnerUnwritable();
        await keys.write('data_owner', 'uA'.codeUnits);
        keys.broken = true;
        final f = await pumpFlow(tester, keys: keys);
        f.api.on(
          'POST',
          '/v1/auth/firebase',
          (_) => FakeReply(200, reply('uB')),
        );
        await tester.tap(_button('Continue with Google'));
        await tester.pumpAndSettle();
        await settleReal(tester);
        expect(f.auth, isA<SignedOut>());
        expect(
          find.text("Couldn't check this phone's data. Try again."),
          findsOneWidget,
        );
        expect(keys.values['session'], isEmpty);
      });

      shellTest('reads that cannot be turned back on keep B out', (
        tester,
      ) async {
        final keys = _MarkUnwritable();
        final f = await pumpFlow(tester, keys: keys);
        f.api.on(
          'POST',
          '/v1/auth/firebase',
          (_) => FakeReply(200, reply('uB')),
        );
        await tester.tap(_button('Continue with Google'));
        await tester.pumpAndSettle();
        await settleReal(tester);
        expect(f.auth, isA<SignedOut>());
        expect(keys.values['session'], isEmpty);
      });

      shellTest('no owner yet: B is recorded and nothing is wiped', (
        tester,
      ) async {
        final f = await pumpFlow(tester);
        f.api.on(
          'POST',
          '/v1/auth/firebase',
          (_) => FakeReply(200, reply('uB')),
        );
        await tester.tap(_button('Continue with Google'));
        await tester.pumpAndSettle();
        expect(String.fromCharCodes((await f.keys.read('data_owner'))!), 'uB');
        expect(f.container.read(dataClearedNoticeProvider), isFalse);
      });

      shellTest('Home says it once', (tester) async {
        final engine = await openEngine(tester);
        await pumpApp(
          tester,
          engine,
          overrides: [dataClearedNoticeProvider.overrideWith(_Shown.new)],
        );
        expect(find.textContaining('last account'), findsOneWidget);
        expect(
          ProviderScope.containerOf(
            tester.element(find.byType(HomePage)),
          ).read(dataClearedNoticeProvider),
          isFalse,
        );
      });
    });

    group('invite code', () {
      Map<String, Object?> body(FlowApp f, String path) =>
          f.api.requests.firstWhere((r) => r.path == path).body!
              as Map<String, Object?>;

      shellTest('is sent, upper-cased, when typed', (tester) async {
        final f = await pumpFlow(tester);
        await tester.tap(find.text('Have an invite code?'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextField, 'Invite code'),
          ' ab12cd ',
        );
        await tester.tap(_button('Continue with Google'));
        await tester.pumpAndSettle();
        expect(body(f, '/v1/auth/firebase')['referralCode'], 'AB12CD');
      });

      shellTest('goes with a Truecaller sign-in too', (tester) async {
        final fake = FakeSignIn()..truecallerOk = true;
        final f = await pumpFlow(tester, signIn: fake);
        await tester.tap(find.text('Have an invite code?'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextField, 'Invite code'),
          'AB12CD',
        );
        await tester.tap(_button('One-tap login'));
        await tester.pumpAndSettle();
        expect(body(f, '/v1/auth/truecaller')['referralCode'], 'AB12CD');
      });

      shellTest('is left out when empty', (tester) async {
        final f = await pumpFlow(tester);
        await tester.tap(_button('Continue with Google'));
        await tester.pumpAndSettle();
        expect(
          body(f, '/v1/auth/firebase').containsKey('referralCode'),
          isFalse,
        );
      });

      shellTest('a code that is not shaped like one stops the sign-in', (
        tester,
      ) async {
        final f = await pumpFlow(tester);
        await tester.tap(find.text('Have an invite code?'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextField, 'Invite code'),
          'AB',
        );
        await tester.tap(_button('Continue with Google'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('invite code does not look right'),
          findsOneWidget,
        );
        expect(f.api.count('POST', '/v1/auth/firebase'), 0);
        expect(f.signIn.calls, 0);
        // The phone path checks it too.
        await tester.enterText(
          find.widgetWithText(TextField, 'Mobile number'),
          '9876543210',
        );
        await tester.tap(_button('Get OTP'));
        await tester.pumpAndSettle();
        expect(f.signIn.sent, isEmpty);
      });

      shellTest('the phone path carries it through the code screen', (
        tester,
      ) async {
        final f = await pumpFlow(tester);
        await tester.tap(find.text('Have an invite code?'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextField, 'Invite code'),
          'AB12CD',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Mobile number'),
          '9876543210',
        );
        await tester.tap(_button('Get OTP'));
        await tester.pumpAndSettle();
        await _type(tester, '123456');
        expect(body(f, '/v1/auth/firebase')['referralCode'], 'AB12CD');
      });
    });

    for (final (reply, text) in [
      (const FakeReply(409, {'error': 'identity_conflict'}), 'already linked'),
      (const FakeReply(503, {'error': 'provider_unavailable'}), 'not working'),
      (const FakeReply(429, {'error': 'rate_limited'}), 'Too many'),
      (const FakeReply(401, {'error': 'invalid_token'}), 'did not work'),
      (const FakeReply(500), 'did not work'),
      (const FakeReply(409, {'error': 'other'}), 'did not work'),
    ]) {
      shellTest('the backend answering ${reply.status} shows an error', (
        tester,
      ) async {
        final f = await pumpFlow(tester);
        f.api.on('POST', '/v1/auth/firebase', (_) => reply);
        await tester.tap(_button('Continue with Google'));
        await tester.pumpAndSettle();
        expect(find.textContaining(text), findsOneWidget);
        expect(f.auth, isA<SignedOut>());
      });
    }

    shellTest('no connection to the backend shows the network message', (
      tester,
    ) async {
      final f = await pumpFlow(tester);
      f.api.on('POST', '/v1/auth/firebase', (_) => throw StateError('down'));
      await tester.tap(_button('Continue with Google'));
      await tester.pumpAndSettle();
      expect(find.textContaining('No connection'), findsOneWidget);
    });

    shellTest('a malformed reply is a generic failure', (tester) async {
      final f = await pumpFlow(tester);
      f.api.on(
        'POST',
        '/v1/auth/firebase',
        (_) => const FakeReply(200, {'accessToken': 1}),
      );
      await tester.tap(_button('Continue with Google'));
      await tester.pumpAndSettle();
      expect(find.textContaining('did not work'), findsOneWidget);
    });

    shellTest('buttons are off while a request runs, and only one starts', (
      tester,
    ) async {
      final f = await pumpFlow(tester);
      f.signIn.hold = Completer<void>();
      await tester.tap(_button('Continue with Google'));
      await tester.pump();
      expect(
        tester.widget<FincyButton>(_button('Continue with Google')).busy,
        isTrue,
        reason: 'the pressed button shows the progress',
      );
      expect(
        tester.widget<FincyButton>(_button('Continue with Google')).onPressed,
        isNull,
      );
      final container = f.container;
      await container.read(signInControllerProvider.notifier).google();
      await container.read(signInControllerProvider.notifier).apple();
      expect(f.signIn.calls, 1);
      f.signIn.hold!.complete();
      await tester.pumpAndSettle();
      expect(f.auth, isA<Onboarding>());
    });
  });

  shellTest('sign-in stays busy until the owner check is done', (tester) async {
    final keys = _SlowOwner();
    final f = await pumpFlow(tester, keys: keys);
    final ctl = f.container.read(signInControllerProvider.notifier);
    late SignInState during;
    await tester.runAsync(() async {
      keys.gate = Completer<void>(); // made in the real zone
      final first = ctl.google();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      // Neither a back nor another method makes the screen look ready.
      ctl.changeNumber();
      during = f.container.read(signInControllerProvider);
      final second = ctl.google();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      keys.gate!.complete();
      await first;
      await second;
    });
    await tester.pumpAndSettle();
    await settleReal(tester);
    expect(during.busy, isTrue);
    expect(f.signIn.calls, 1);
    expect(f.container.read(signInControllerProvider).busy, isFalse);
  });

  group('code screen', () {
    shellTest('the number goes out as +91 and the code screen opens', (
      tester,
    ) async {
      final f = await pumpFlow(tester);
      await _sendOtp(tester);
      expect(f.signIn.sent, ['+919876543210']);
      expect(find.byType(OtpPage), findsOneWidget);
      expect(find.text('Sent to +91 98765 43210'), findsOneWidget);
      expect(
        find.text(
          'Fincy is reading the code from your SMS. You can also type it.',
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Resend code in 0:30'), findsOneWidget);
    });

    shellTest('iPhone has no SMS auto-read note', (tester) async {
      await pumpFlow(tester, platform: TargetPlatform.iOS);
      await _sendOtp(tester);
      expect(
        find.text(
          'Fincy is reading the code from your SMS. You can also type it.',
        ),
        findsNothing,
      );
    });

    shellTest('six digits confirm by themselves and sign in', (tester) async {
      final f = await pumpFlow(tester);
      await _sendOtp(tester);
      await _type(tester, '482910');
      expect(f.signIn.confirmed, ['482910']);
      expect(find.byType(NamePage), findsOneWidget);
    });

    shellTest('Verify is off until six digits are typed', (tester) async {
      final f = await pumpFlow(tester);
      await _sendOtp(tester);
      for (final code in ['', '4829']) {
        await _type(tester, code);
        expect(tester.widget<FincyButton>(_button('Verify')).onPressed, isNull);
      }
      expect(f.signIn.confirmed, isEmpty);
      f.signIn.fail['confirm'] = const SignInFailure(
        SignInFailureKind.invalidCode,
      );
      await _type(tester, '482910');
      await tester.tap(_button('Verify'));
      await tester.pumpAndSettle();
      expect(f.signIn.confirmed, ['482910', '482910']);
    });

    shellTest('an expired code says to ask for a new one', (tester) async {
      final f = await pumpFlow(tester);
      await _sendOtp(tester);
      f.signIn.fail['confirm'] = const SignInFailure(
        SignInFailureKind.codeExpired,
      );
      await _type(tester, '111111');
      expect(
        find.text('That code has expired. Ask for a new one.'),
        findsOneWidget,
      );
    });

    shellTest('system back forgets the number', (tester) async {
      final f = await pumpFlow(tester);
      await _sendOtp(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(OtpPage), findsNothing);
      f.signIn.fail['google'] = const SignInFailure(
        SignInFailureKind.cancelled,
      );
      await tester.tap(_button('Continue with Google'));
      await tester.pumpAndSettle();
      expect(find.byType(OtpPage), findsNothing);
      expect(f.container.read(signInControllerProvider).phone, isNull);
    });

    shellTest('a wrong code shows the error and stays', (tester) async {
      final f = await pumpFlow(tester);
      await _sendOtp(tester);
      f.signIn.fail['confirm'] = const SignInFailure(
        SignInFailureKind.invalidCode,
      );
      await _type(tester, '111111');
      expect(find.textContaining('not right'), findsOneWidget);
      expect(find.byType(OtpPage), findsOneWidget);
      expect(
        find.text(
          'Fincy is reading the code from your SMS. You can also type it.',
        ),
        findsNothing,
      );
    });

    shellTest('too many attempts disables Verify', (tester) async {
      final f = await pumpFlow(tester);
      await _sendOtp(tester);
      f.signIn.fail['confirm'] = const SignInFailure(
        SignInFailureKind.tooManyAttempts,
      );
      await _type(tester, '111111');
      expect(find.textContaining('Too many attempts'), findsOneWidget);
      expect(tester.widget<FincyButton>(_button('Verify')).onPressed, isNull);
    });

    shellTest('a cancelled confirm shows no error', (tester) async {
      final f = await pumpFlow(tester);
      await _sendOtp(tester);
      f.signIn.fail['confirm'] = const SignInFailure(
        SignInFailureKind.cancelled,
      );
      await _type(tester, '111111');
      expect(find.textContaining('not right'), findsNothing);
    });

    shellTest('a confirm held open shows progress and ignores a second', (
      tester,
    ) async {
      final f = await pumpFlow(tester);
      await _sendOtp(tester);
      f.signIn.hold = Completer<void>();
      await tester.enterText(find.byType(TextField), '123456');
      await tester.pump();
      expect(
        tester
            .widget<FincyButton>(find.widgetWithText(FincyButton, 'Verify'))
            .busy,
        isTrue,
        reason: 'the pressed button shows the progress',
      );
      await f.container.read(signInControllerProvider.notifier).confirm('1');
      expect(f.signIn.confirmed, ['123456']);
      f.signIn.hold!.complete();
      await tester.pumpAndSettle();
    });

    shellTest('the code read from SMS signs in without typing', (tester) async {
      final f = await pumpFlow(tester);
      await _sendOtp(tester);
      f.signIn.autoVerify!(const SignInResult.firebase('auto-token'));
      await tester.pumpAndSettle();
      expect(f.api.requests.any((r) => r.path == '/v1/auth/firebase'), isTrue);
      expect(find.byType(NamePage), findsOneWidget);
    });

    shellTest('Resend appears after 30 seconds and asks for a new code', (
      tester,
    ) async {
      final f = await pumpFlow(tester);
      await _sendOtp(tester);
      await tester.pump(const Duration(seconds: 29));
      expect(find.bySemanticsLabel('Resend code in 0:01'), findsOneWidget);
      expect(find.text('Resend code'), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      expect(_button('Resend code'), findsOneWidget);
      await tester.tap(_button('Resend code'));
      await tester.pumpAndSettle();
      expect(f.signIn.sent, ['+919876543210', '+919876543210']);
      expect(find.bySemanticsLabel('Resend code in 0:30'), findsOneWidget);
    });

    shellTest('a failed resend keeps the code screen and shows the error', (
      tester,
    ) async {
      final f = await pumpFlow(tester);
      await _sendOtp(tester);
      await tester.pump(const Duration(seconds: 30));
      f.signIn.fail['send'] = const SignInFailure(SignInFailureKind.network);
      await tester.tap(_button('Resend code'));
      await tester.pumpAndSettle();
      expect(find.byType(OtpPage), findsOneWidget);
      expect(find.textContaining('No connection'), findsOneWidget);
    });

    shellTest('Change number and Back return to the phone field', (
      tester,
    ) async {
      final f = await pumpFlow(tester);
      await _sendOtp(tester);
      await tester.tap(_button('Change number'));
      await tester.pumpAndSettle();
      expect(find.byType(SignInPage), findsOneWidget);
      await _sendOtp(tester);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(SignInPage), findsOneWidget);
      expect(f.signIn.sent, hasLength(2));
    });

    shellTest('resend without a sent code does nothing', (tester) async {
      final f = await pumpFlow(tester);
      await f.container.read(signInControllerProvider.notifier).resend();
      expect(f.signIn.sent, isEmpty);
    });
  });

  group('one code screen only', () {
    int depth(WidgetTester tester) =>
        find.byType(OtpPage, skipOffstage: false).evaluate().length;

    shellTest('a wrong code and a resend never stack another code screen', (
      tester,
    ) async {
      final f = await pumpFlow(tester);
      await _sendOtp(tester);
      expect(depth(tester), 1);
      f.signIn.fail['confirm'] = const SignInFailure(
        SignInFailureKind.invalidCode,
      );
      await tester.enterText(find.byType(TextField), '1111');
      await tester.pump();
      await _type(tester, '111111');
      expect(depth(tester), 1);
      // The screen stayed in place: the timer and the typed digits survive.
      expect(find.text('111111'), findsOneWidget);
      await tester.pump(const Duration(seconds: 30));
      await tester.tap(_button('Resend code'));
      await tester.pumpAndSettle();
      expect(depth(tester), 1);
      expect(find.text('Sent to +91 98765 43210'), findsOneWidget);
      await tester.tap(_button('Change number'));
      await tester.pumpAndSettle();
      expect(depth(tester), 0);
      expect(find.byType(SignInPage), findsOneWidget);
    });

    shellTest('two codes read at once sign in once', (tester) async {
      final f = await pumpFlow(tester);
      await _sendOtp(tester);
      f.api.gate = Future<void>.delayed(const Duration(milliseconds: 50));
      f.signIn.autoVerify!(const SignInResult.firebase('a'));
      f.signIn.autoVerify!(const SignInResult.firebase('b'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pumpAndSettle();
      expect(f.api.count('POST', '/v1/auth/firebase'), 1);
    });
  });

  group('unavailable service', () {
    test('results built at run time carry their fields', () {
      final token = DateTime.now().toString();
      final f = SignInResult.firebase(token, displayName: token);
      expect((f.idToken, f.isTruecaller), (token, false));
      final t = SignInResult.truecaller(
        authorizationCode: token,
        codeVerifier: token,
      );
      expect((t.authorizationCode, t.isTruecaller), (token, true));
    });

    test('every method says unavailable', () async {
      const s = UnavailableSignInService();
      expect(await s.truecallerAvailable(), isFalse);
      expect(await s.phoneHint(), isNull);
      expect(await s.currentProvider(), isNull);
      expect(await s.recentIdToken(), isNull);
      for (final call in <Future<Object?> Function()>[
        s.truecaller,
        () => s.sendCode('+91', onAutoVerified: (_) {}),
        () => s.confirmCode('1'),
        s.google,
        s.apple,
      ]) {
        await expectLater(
          call(),
          throwsA(
            isA<SignInFailure>().having(
              (e) => e.kind,
              'kind',
              SignInFailureKind.unavailable,
            ),
          ),
        );
      }
      expect(
        const SignInFailure(SignInFailureKind.failed).toString(),
        'SignInFailure(SignInFailureKind.failed)',
      );
    });
  });

  for (final dark in [true, false]) {
    for (final page in ['signin', 'otp']) {
      shellTest('$page at 320 dp and text 2.0 (dark: $dark)', (tester) async {
        await pumpFlow(
          tester,
          size: const Size(320, 568),
          textScale: 2,
          dark: dark,
        );
        if (page == 'otp') await _sendOtp(tester);
        expect(tester.takeException(), isNull);
        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, -2000),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }
}
