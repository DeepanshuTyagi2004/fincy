import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/notification_ingest.dart';
import 'package:fincy/features/onboarding/notif_access_page.dart';
import 'package:fincy/features/onboarding/notifications_page.dart';
import 'package:fincy/features/onboarding/sms_disclosure_page.dart';
import 'package:fincy/features/banks/supported_banks_page.dart';
import 'package:fincy/l10n/gen/app_localizations_en.dart';
import 'package:fincy/platform/contract.g.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_host_api.dart';
import '../../support/flow_harness.dart';
import '../../support/shell_harness.dart';

Finder _button(String label) => find.widgetWithText(FincyButton, label);

void main() {
  shellTest('allow opens notification settings', (tester) async {
    final f = await pumpFlow(
      tester,
      initial: const Onboarding(OnboardingStep.notifAccess),
    );
    expect(find.byType(NotifAccessPage), findsOneWidget);
    expect(
      find.textContaining('Android opens a settings screen'),
      findsNothing,
    );
    await tester.tap(_button('Allow notification access'));
    await tester.pumpAndSettle();
    expect(f.host.notificationSettingsOpened, 1);
    expect(find.byType(NotifAccessPage), findsOneWidget);
    expect(
      find.textContaining('Android opens a settings screen'),
      findsOneWidget,
    );
  });

  shellTest('the disclosure names the same apps as Settings', (tester) async {
    await pumpFlow(
      tester,
      initial: const Onboarding(OnboardingStep.notifAccess),
    );
    expect(
      find.textContaining(AppLocalizationsEn().notifAccessApps),
      findsOneWidget,
    );
  });

  shellTest('the disclosure says Gmail only wakes a check of the mailbox', (
    tester,
  ) async {
    await pumpFlow(
      tester,
      initial: const Onboarding(OnboardingStep.notifAccess),
    );
    expect(
      find.text(AppLocalizationsEn().notifAccessGmail, findRichText: true),
      findsOneWidget,
    );
  });

  shellTest('not now advances', (tester) async {
    final f = await pumpFlow(
      tester,
      initial: const Onboarding(OnboardingStep.notifAccess),
    );
    await tester.tap(_button('Not now'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationsPage), findsOneWidget);
    expect(f.host.notificationSettingsOpened, 0);
  });

  shellTest('access switched on in settings moves the flow on', (tester) async {
    final f = await pumpFlow(
      tester,
      initial: const Onboarding(OnboardingStep.notifAccess),
    );
    f.host.notificationAccess = true;
    await f.container.read(notificationAccessProvider.notifier).sync();
    await tester.pumpAndSettle();
    expect(find.byType(NotificationsPage), findsOneWidget);
  });

  shellTest('already granted advances on arrival', (tester) async {
    await pumpFlow(
      tester,
      initial: const Onboarding(OnboardingStep.notifAccess),
      host: FakeHostApi()..notificationAccess = true,
    );
    await tester.pumpAndSettle();
    expect(find.byType(NotificationsPage), findsOneWidget);
  });

  shellTest('access already known on at the first frame advances', (
    tester,
  ) async {
    await pumpFlow(
      tester,
      initial: const Onboarding(OnboardingStep.notifAccess),
      overrides: [notificationAccessProvider.overrideWith(_KnownOn.new)],
    );
    await tester.pumpAndSettle();
    expect(find.byType(NotificationsPage), findsOneWidget);
  });

  shellTest('banks leads here on Android and skips it on iPhone', (
    tester,
  ) async {
    await pumpFlow(tester, initial: const Onboarding(OnboardingStep.banks));
    expect(find.byType(SupportedBanksPage), findsOneWidget);
    await tester.tap(_button('Continue'));
    await tester.pumpAndSettle();
    // The Gmail step sits between banks and notification access.
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(find.byType(NotifAccessPage), findsOneWidget);
  });

  shellTest('iPhone goes from the swipes straight to Shortcuts', (
    tester,
  ) async {
    await pumpFlow(
      tester,
      platform: TargetPlatform.iOS,
      initial: const Onboarding(OnboardingStep.swipes),
    );
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.byType(NotifAccessPage), findsNothing);
    expect(find.byType(SmsDisclosurePage), findsNothing);
  });

  shellTest('fits a small phone at 200% text', (tester) async {
    await pumpFlow(
      tester,
      size: const Size(320, 568),
      textScale: 2,
      initial: const Onboarding(OnboardingStep.notifAccess),
      host: FakeHostApi(permission: SmsPermissionStateMsg.denied),
    );
    expect(tester.takeException(), isNull);
  });

  shellTest('the last card scrolls clear of the buttons at 390 x 844', (
    tester,
  ) async {
    await pumpFlow(
      tester,
      size: const Size(390, 844),
      initial: const Onboarding(OnboardingStep.notifAccess),
    );
    final scroll = find
        .descendant(
          of: find.byType(NotifAccessPage),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.drag(scroll, const Offset(0, -2000));
    await tester.pumpAndSettle();
    final last = tester.getRect(find.textContaining('never leaves your phone'));
    final allow = tester.getRect(_button('Allow notification access'));
    // Past the fade (one gutter) and clear of the button block.
    expect(last.bottom, lessThan(allow.top - 16));
    expect(tester.takeException(), isNull);
  });
}

/// Access that is already known to be on when the page first builds.
class _KnownOn extends NotificationAccess {
  @override
  bool? build() => true;
}
