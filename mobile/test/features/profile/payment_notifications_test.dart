import 'package:fincy/app/gmail/gmail_state.dart';
import 'package:fincy/app/import_controller.dart';
import 'package:fincy/l10n/gen/app_localizations_en.dart';
import 'package:fincy/app/notification_ingest.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/widgets/list_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/profile_harness.dart';
import '../../support/shell_harness.dart';

/// Access state fixed by the test; counts the syncs and settings opens.
class _Access extends NotificationAccess {
  _Access(this.initial);

  final bool? initial;
  int syncs = 0;
  int opened = 0;

  @override
  bool? build() => initial;

  @override
  Future<void> sync() async => syncs++;

  @override
  Future<void> openSettings() async => opened++;
}

/// A Gmail state fixed by the test.
class _Gmail extends GmailController {
  _Gmail(this.initial);

  final GmailState initial;

  @override
  GmailState build() => initial;
}

Future<void> _open(
  WidgetTester tester,
  _Access access, {
  String location = '/settings',
  TargetPlatform? platform,
  List<Override> extra = const [],
}) async {
  final rig = ProfileRig(FakeApi());
  final engine = await openEngine(tester);
  await rig.pump(
    tester,
    engine,
    location: location,
    overrides: <Override>[
      notificationAccessProvider.overrideWith(() => access),
      if (platform != null) platformProvider.overrideWithValue(platform),
      ...extra,
    ],
  );
}

final _row = find.widgetWithText(ListRow, 'Read payment notifications');

void main() {
  shellTest('the Your data row reflects an access that is on', (tester) async {
    await _open(tester, _Access(true), location: '/settings/alerts');
    await see(tester, _row);
    expect(
      find.descendant(of: _row, matching: find.text('On')),
      findsOneWidget,
    );
  });

  shellTest('the Your data row reflects an access that is off', (tester) async {
    await _open(tester, _Access(false), location: '/settings/alerts');
    await see(tester, _row);
    expect(
      find.descendant(of: _row, matching: find.text('Off')),
      findsOneWidget,
    );
  });

  shellTest('the row has no state until the first check ends', (tester) async {
    await _open(tester, _Access(null), location: '/settings/alerts');
    await see(tester, _row);
    expect(find.descendant(of: _row, matching: find.text('On')), findsNothing);
    expect(find.descendant(of: _row, matching: find.text('Off')), findsNothing);
  });

  shellTest('iPhone has no row', (tester) async {
    await _open(
      tester,
      _Access(false),
      location: '/settings/alerts',
      platform: TargetPlatform.iOS,
    );
    expect(_row, findsNothing);
  });

  shellTest('the section shows the state and opens Android settings', (
    tester,
  ) async {
    final access = _Access(false);
    await _open(tester, access, location: '/settings/alerts');
    await see(tester, _row);
    await tester.tap(_row);
    await settleReal(tester);
    await see(tester, find.text('Notification access is off'));
    expect(access.syncs, 1);
    await tester.tap(find.widgetWithText(FincyButton, 'Open Android settings'));
    await tester.pump();
    expect(access.opened, 1);
  });

  shellTest('Settings names the same apps as the onboarding disclosure', (
    tester,
  ) async {
    await _open(
      tester,
      _Access(false),
      location: '/settings/payment-notifications',
    );
    final apps = AppLocalizationsEn().notifAccessApps;
    expect(find.textContaining(apps), findsOneWidget);
    expect(apps, contains('Paytm'));
  });

  shellTest('Settings shows the same disclosure strings as onboarding', (
    tester,
  ) async {
    await _open(
      tester,
      _Access(false),
      location: '/settings/payment-notifications',
    );
    final l10n = AppLocalizationsEn();
    for (final text in [
      l10n.notifAccessReads(l10n.notifAccessApps),
      l10n.notifAccessIgnores,
      l10n.notifAccessStays,
      l10n.notifAccessGmail,
    ]) {
      expect(find.text(text), findsOneWidget);
    }
    expect(l10n.notifAccessIgnores, contains('does not read SMS'));
    expect(l10n.notifAccessStays, contains('switch this off any time'));
    expect(
      l10n.notifAccessGmail,
      contains('does not read the Gmail notification'),
    );
  });

  const emailRows = <(GmailState, String?)>[
    (GmailLoading(), null),
    (NotLinked(), 'Not linked'),
    (Linked('a@b.in', null), 'Linked'),
    (Offline('a@b.in', null), 'Linked'),
  ];
  for (final (state, shown) in emailRows) {
    shellTest(
      'the Email row for ${state.runtimeType} shows ${shown ?? 'no state'}',
      (tester) async {
        await _open(
          tester,
          _Access(false),
          extra: [gmailStateProvider.overrideWith(() => _Gmail(state))],
        );
        final email = find.widgetWithText(ListRow, 'Email');
        await see(tester, email);
        for (final text in ['Linked', 'Not linked']) {
          expect(
            find.descendant(of: email, matching: find.text(text)),
            text == shown ? findsOneWidget : findsNothing,
          );
        }
      },
    );
  }

  shellTest('the section shows access that is on', (tester) async {
    await _open(
      tester,
      _Access(true),
      location: '/settings/payment-notifications',
    );
    await see(tester, find.text('Notification access is on'));
  });
}
