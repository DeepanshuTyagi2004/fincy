import 'dart:convert';

import 'package:fincy/features/onboarding/alert_sample.dart';
import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/import_controller.dart';
import 'package:fincy/app/onboarding_flag.dart';
import 'package:fincy/app/user_name.dart';
import 'package:fincy/features/banks/supported_banks_page.dart';
import 'package:fincy/features/onboarding/notif_access_page.dart';
import 'package:fincy/features/home/home_page.dart';
import 'package:fincy/app/gmail/gmail_providers.dart';
import 'package:fincy/app/gmail/gmail_state.dart';
import 'package:fincy/features/onboarding/email_page.dart';
import 'package:fincy/features/onboarding/import_page.dart';
import 'package:fincy/features/onboarding/name_page.dart';
import 'package:fincy/features/onboarding/notification_permission.dart';
import 'package:fincy/features/onboarding/notifications_page.dart';
import 'package:fincy/features/onboarding/onboarding_flow.dart';
import 'package:fincy/features/onboarding/shortcuts_page.dart';
import 'package:fincy/features/onboarding/sms_disclosure_page.dart';
import 'package:fincy/features/onboarding/swipes_page.dart';
import 'package:fincy/platform/contract.g.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';
import '../support/fake_host_api.dart';
import '../support/flow_harness.dart';
import '../support/gmail_fakes.dart';
import '../support/memory_key_store.dart';
import '../support/shell_harness.dart';

Finder _button(String label) => find.widgetWithText(FincyButton, label);

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(_button(label));
  await tester.pumpAndSettle();
}

void main() {
  group('name', () {
    shellTest('saves the name and moves on to the swipes', (tester) async {
      final f = await pumpFlow(
        tester,
        initial: const Onboarding(OnboardingStep.name),
      );
      expect(find.byType(NamePage), findsOneWidget);
      expect(tester.widget<FincyButton>(_button('Continue')).onPressed, isNull);
      await tester.enterText(find.byType(TextField), '  Asha  ');
      await tester.pump();
      await _tap(tester, 'Continue');
      final patch = f.api.requests.firstWhere((r) => r.method == 'PATCH');
      expect(patch.path, '/v1/me');
      expect(patch.body, {'name': 'Asha'});
      expect(find.byType(SwipesPage), findsOneWidget);
    });

    shellTest('the typed name is the one the app uses at once', (tester) async {
      final f = await pumpFlow(
        tester,
        initial: const Onboarding(OnboardingStep.name),
      );
      f.api
        ..on('GET', '/v1/me', (_) {
          return const FakeReply(200, {'id': 'u1', 'name': 'Asha'});
        })
        ..on('PATCH', '/v1/me', (_) {
          return const FakeReply(200, {'id': 'u1', 'name': 'Meera'});
        });
      f.container.listen(userNameProvider, (_, _) {});
      await tester.pumpAndSettle();
      expect(f.container.read(userNameProvider), 'Asha');
      await tester.enterText(find.byType(TextField), 'Meera');
      await tester.pump();
      await _tap(tester, 'Continue');
      expect(f.container.read(userNameProvider), 'Meera');
    });

    shellTest('a failed save shows an error; typing clears it; Skip moves on', (
      tester,
    ) async {
      final f = await pumpFlow(
        tester,
        initial: const Onboarding(OnboardingStep.name),
      );
      f.api.on('PATCH', '/v1/me', (_) => const FakeReply(500));
      await tester.enterText(find.byType(TextField), 'Asha');
      await tester.pump();
      await _tap(tester, 'Continue');
      expect(
        find.text('Could not save your name. Try again, or skip for now.'),
        findsOneWidget,
      );
      expect(find.byType(NamePage), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Asha K');
      await tester.pump();
      expect(find.textContaining('Could not save'), findsNothing);
      await _tap(tester, 'Skip for now');
      expect(find.byType(SwipesPage), findsOneWidget);
    });

    shellTest('an empty name does nothing', (tester) async {
      final f = await pumpFlow(
        tester,
        initial: const Onboarding(OnboardingStep.name),
      );
      await tester.enterText(find.byType(TextField), '   ');
      await tester.pump();
      expect(tester.widget<FincyButton>(_button('Continue')).onPressed, isNull);
      expect(f.api.count('PATCH', '/v1/me'), 0);
    });
  });

  group('the practice card', () {
    shellTest('shows the step, and Next goes on to SMS without a swipe', (
      tester,
    ) async {
      await pumpFlow(tester, initial: const Onboarding(OnboardingStep.swipes));
      expect(find.bySemanticsLabel('Step 2 of 7'), findsOneWidget);
      expect(find.text('₹640'), findsOneWidget);
      expect(find.textContaining('Example'), findsOneWidget);
      await _tap(tester, 'Next');
      expect(find.byType(SmsDisclosurePage), findsOneWidget);
    });

    for (final (label, told) in [
      ('Yes', 'That is a yes. Fincy saves it and learns.'),
      ('Later', 'Left for later. Fincy asks again.'),
    ]) {
      shellTest('$label answers the card and says what it did', (tester) async {
        final f = await pumpFlow(
          tester,
          initial: const Onboarding(OnboardingStep.swipes),
        );
        await _tap(tester, label);
        expect(find.text(told), findsOneWidget);
        expect(tester.widget<FincyButton>(_button(label)).onPressed, isNull);
        // Practice only: still on this step, nothing sent.
        expect(find.byType(SwipesPage), findsOneWidget);
        expect(f.api.requests.where((r) => r.method != 'GET'), isEmpty);
      });
    }

    shellTest('a swipe of the card answers it too', (tester) async {
      await pumpFlow(
        tester,
        initial: const Onboarding(OnboardingStep.swipes),
        reducedMotion: false,
      );
      await tester.fling(find.text('₹640'), const Offset(400, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.textContaining('That is a yes'), findsOneWidget);
    });

    shellTest('iPhone names no SMS and has no Shortcuts step', (tester) async {
      await pumpFlow(
        tester,
        initial: const Onboarding(OnboardingStep.swipes),
        platform: TargetPlatform.iOS,
      );
      expect(find.textContaining('SMS'), findsNothing);
      expect(find.bySemanticsLabel('Step 2 of 4'), findsOneWidget);
      await _tap(tester, 'Next');
      expect(find.byType(EmailPage), findsOneWidget);
      await _tap(tester, 'Not now');
      expect(find.byType(ShortcutsPage), findsNothing);
      expect(find.byType(NotificationsPage), findsOneWidget);
      expect(find.byType(AlertSample), findsOneWidget);
      expect(find.text('Payment alerts'), findsWidgets);
      expect(find.text('Split updates'), findsWidgets);
      expect(find.textContaining('Unusual'), findsNothing);
    });
  });

  group('SMS and import (Android)', () {
    shellTest('Not now skips the import and goes to notifications', (
      tester,
    ) async {
      final f = await pumpFlow(
        tester,
        initial: const Onboarding(OnboardingStep.sms),
      );
      expect(find.text('Read bank messages on this phone'), findsOneWidget);
      expect(f.host.requests, 0);
      await _tap(tester, 'Not now');
      expect(f.host.requests, 0);
      expect(find.byType(SupportedBanksPage), findsOneWidget);
      await _tap(tester, 'Continue');
      expect(find.byType(EmailPage), findsOneWidget);
      await _tap(tester, 'Not now');
      expect(find.byType(NotifAccessPage), findsOneWidget);
      await _tap(tester, 'Not now');
      expect(find.byType(NotificationsPage), findsOneWidget);
    });

    shellTest(
      'Allow goes to the banks, email, notification access, notifications, the import, then Home',
      (tester) async {
        final f = await pumpFlow(
          tester,
          initial: const Onboarding(OnboardingStep.sms),
        );
        await _tap(tester, 'Allow SMS access');
        expect(f.host.requests, 1);
        expect(find.byType(SupportedBanksPage), findsOneWidget);
        await _tap(tester, 'Continue');
        expect(find.byType(EmailPage), findsOneWidget);
        await _tap(tester, 'Not now');
        expect(find.byType(NotifAccessPage), findsOneWidget);
        await _tap(tester, 'Not now');
        expect(find.byType(NotificationsPage), findsOneWidget);
        await _tap(tester, 'Allow notifications');
        expect(f.notifications.asked, 1);
        expect(find.byType(ImportPage), findsOneWidget);
        await _tap(tester, 'Continue to Home');
        expect(f.auth, isA<Ready>());
        expect(find.byType(HomePage), findsOneWidget);
        expect(await readOnboarded(f.keys), isTrue);
      },
    );

    for (final (inbox, title, ways) in [
      (sampleInbox(), "You're all set", <String>[]),
      (
        <InboxSmsMsg>[],
        'No bank payments found',
        ['Link Gmail', 'Add payments yourself'],
      ),
    ]) {
      shellTest('the sign-up import ends on "$title"', (tester) async {
        final f = await pumpFlow(
          tester,
          initial: const Onboarding(OnboardingStep.sms),
          host: FakeHostApi(inbox: inbox),
        );
        await _tap(tester, 'Allow SMS access');
        await _tap(tester, 'Continue');
        await _tap(tester, 'Not now');
        await _tap(tester, 'Not now');
        await _tap(tester, 'Not now');
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();
        expect(find.byType(ImportPage), findsOneWidget);
        expect(find.text(title), findsOneWidget);
        for (final way in ways) {
          expect(_button(way), findsOneWidget);
        }
        await _tap(tester, 'Continue to Home');
        expect(f.auth, isA<Ready>());
      });
    }

    shellTest('permission granted in settings moves on from the disclosure', (
      tester,
    ) async {
      final f = await pumpFlow(
        tester,
        initial: const Onboarding(OnboardingStep.sms),
        host: FakeHostApi(
          permission: SmsPermissionStateMsg.denied,
          requestResult: SmsPermissionStateMsg.permanentlyDenied,
        ),
      );
      await _tap(tester, 'Allow SMS access');
      expect(find.text('Open settings'), findsOneWidget);
      f.host.permission = SmsPermissionStateMsg.granted;
      // The resume check starts the import, which sees the grant.
      await tester.runAsync(
        () => f.container.read(importControllerProvider.notifier).start(),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SmsDisclosurePage), findsNothing);
      expect(find.byType(SupportedBanksPage), findsOneWidget);
    });

    shellTest('import with the permission missing offers the disclosure', (
      tester,
    ) async {
      await pumpFlow(tester, initial: const Onboarding(OnboardingStep.import));
      expect(find.byType(ImportPage), findsOneWidget);
      expect(_button('Allow SMS access'), findsNothing);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      await _tap(tester, 'Continue to Home');
    });

    shellTest('a denied import goes back to the SMS step', (tester) async {
      final f = await pumpFlow(
        tester,
        initial: const Onboarding(OnboardingStep.sms),
        host: FakeHostApi(
          permission: SmsPermissionStateMsg.denied,
          requestResult: SmsPermissionStateMsg.denied,
        ),
      );
      await _tap(tester, 'Allow SMS access');
      expect(find.textContaining('SMS access was not granted'), findsOneWidget);
      expect(f.auth, isA<Onboarding>());
    });
  });

  group('Email', () {
    shellTest('link button shows disclosure then consent', (tester) async {
      final auth = FakeGmailAuthorizer();
      final f = await pumpFlow(
        tester,
        initial: const Onboarding(OnboardingStep.email),
        platform: TargetPlatform.iOS,
        overrides: [
          gmailAuthorizerProvider.overrideWithValue(auth),
          gmailHttpClientProvider.overrideWithValue(FakeGmail().client),
        ],
      );
      expect(find.text('Read bank emails on this phone'), findsOneWidget);
      expect(
        find.textContaining('Only bank and card alert emails'),
        findsOneWidget,
      );
      expect(find.textContaining('never leaves it'), findsOneWidget);
      expect(find.textContaining('unlink Gmail any time'), findsOneWidget);
      expect(auth.links, 0);
      await tester.runAsync(() async {
        await tester.tap(_button('Link Gmail'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      expect(auth.links, 1);
      expect(f.container.read(gmailStateProvider), isNot(isA<NotLinked>()));
      expect(find.byType(NotificationsPage), findsOneWidget);
    });

    shellTest('cancelling Google stays on the page with a note', (
      tester,
    ) async {
      final auth = FakeGmailAuthorizer()..cancel = true;
      await pumpFlow(
        tester,
        initial: const Onboarding(OnboardingStep.email),
        overrides: [gmailAuthorizerProvider.overrideWithValue(auth)],
      );
      await _tap(tester, 'Link Gmail');
      expect(find.textContaining('Gmail was not linked'), findsOneWidget);
      expect(find.byType(EmailPage), findsOneWidget);
    });

    shellTest('a failed link says so and can be retried', (tester) async {
      final auth = FakeGmailAuthorizer()..linkError = StateError('config');
      await pumpFlow(
        tester,
        initial: const Onboarding(OnboardingStep.email),
        overrides: [gmailAuthorizerProvider.overrideWithValue(auth)],
      );
      await _tap(tester, 'Link Gmail');
      expect(find.text('Could not link Gmail. Try again.'), findsOneWidget);
      expect(_button('Link Gmail'), findsOneWidget);
    });

    shellTest('not now advances without linking', (tester) async {
      final auth = FakeGmailAuthorizer();
      final f = await pumpFlow(
        tester,
        initial: const Onboarding(OnboardingStep.email),
        overrides: [gmailAuthorizerProvider.overrideWithValue(auth)],
      );
      await _tap(tester, 'Not now');
      expect(auth.links, 0);
      expect(find.byType(NotifAccessPage), findsOneWidget);
      expect(await readOnboardingStep(f.keys), OnboardingStep.notifAccess);
    });
  });

  group('Shortcuts (iPhone)', () {
    shellTest('three steps; Done goes to notifications, then Home', (
      tester,
    ) async {
      final f = await pumpFlow(
        tester,
        initial: const Onboarding(OnboardingStep.shortcuts),
        platform: TargetPlatform.iOS,
      );
      expect(find.text('Add the shortcut'), findsOneWidget);
      expect(find.text('Turn it on'), findsOneWidget);
      expect(find.text('Allow it once'), findsOneWidget);
      await _tap(tester, 'I have set it up');
      expect(find.byType(NotificationsPage), findsOneWidget);
      await _tap(tester, 'Not now');
      expect(f.notifications.asked, 0);
      expect(f.auth, isA<Ready>());
      expect(find.byType(HomePage), findsOneWidget);
    });

    shellTest('Set up later also moves on', (tester) async {
      await pumpFlow(
        tester,
        initial: const Onboarding(OnboardingStep.shortcuts),
        platform: TargetPlatform.iOS,
      );
      await _tap(tester, 'Set up later');
      expect(find.byType(NotificationsPage), findsOneWidget);
    });
  });

  group('progress', () {
    shellTest('each step is stored so a restart resumes there', (tester) async {
      final f = await pumpFlow(
        tester,
        initial: const Onboarding(OnboardingStep.swipes),
      );
      await _tap(tester, 'Next');
      expect(await readOnboardingStep(f.keys), OnboardingStep.sms);
    });

    test(
      'the step falls back to the name on nothing, junk or a failing store',
      () async {
        final keys = MemoryKeyStore();
        expect(await readOnboardingStep(keys), OnboardingStep.name);
        keys.values['onboarding_step'] = [99];
        expect(await readOnboardingStep(keys), OnboardingStep.name);
        keys.values['onboarding_step'] = utf8.encode(OnboardingStep.banks.name);
        expect(await readOnboardingStep(keys), OnboardingStep.banks);
        keys.values['onboarding_step'] = utf8.encode('gone');
        expect(await readOnboardingStep(keys), OnboardingStep.name);
        expect(await readOnboardingStep(_Broken()), OnboardingStep.name);
      },
    );

    test('a legacy one-byte index still resumes at the same step', () async {
      // Stored by a build before the banks step: the index in the old order
      // (name, swipes, sms, shortcuts, notif, import).
      final keys = MemoryKeyStore();
      const legacy = {
        0: OnboardingStep.name,
        1: OnboardingStep.swipes,
        2: OnboardingStep.sms,
        3: OnboardingStep.shortcuts,
        4: OnboardingStep.notif,
        5: OnboardingStep.import,
      };
      for (final MapEntry(:key, :value) in legacy.entries) {
        keys.values['onboarding_step'] = [key];
        expect(await readOnboardingStep(keys), value);
      }
    });

    shellTest('a store that cannot write does not stop the flow', (
      tester,
    ) async {
      await pumpFlow(
        tester,
        initial: const Onboarding(OnboardingStep.swipes),
        keys: _Broken(),
      );
      await _tap(tester, 'Next');
      expect(find.byType(SmsDisclosurePage), findsOneWidget);
    });
  });

  group('platform stand-ins', () {
    test('the stand-in notification permission says no', () async {
      expect(await const UnavailableNotificationPermission().request(), false);
      expect(
        await const UnavailableNotificationPermission().isGranted(),
        false,
      );
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(await c.read(notificationPermissionProvider).request(), false);
    });
  });

  for (final dark in [true, false]) {
    for (final step in OnboardingStep.values) {
      shellTest('${step.name} at 320 dp and text 2.0 (dark: $dark)', (
        tester,
      ) async {
        await pumpFlow(
          tester,
          initial: Onboarding(step),
          size: const Size(320, 568),
          textScale: 2,
          dark: dark,
          platform: step == OnboardingStep.shortcuts
              ? TargetPlatform.iOS
              : TargetPlatform.android,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }
}

class _Broken extends MemoryKeyStore {
  @override
  Future<List<int>?> read(String name) => throw StateError('down');

  @override
  Future<void> write(String name, List<int> value) => throw StateError('down');
}
