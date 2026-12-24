import 'package:fincy/app/gmail/gmail_providers.dart';
import 'package:fincy/app/gmail/gmail_state.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/widgets/fincy_check.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/gmail_fakes.dart';
import '../../support/memory_key_store.dart';
import '../../support/profile_harness.dart';
import '../../support/shell_harness.dart';
import '../../support/fake_api.dart';

final _lastSync = DateTime.utc(2026, 12, 6, 12);

class _Rig {
  _Rig(this.engine, this.keys, this.gmail, this.auth);

  final FincyEngine engine;
  final MemoryKeyStore keys;
  final FakeGmail gmail;
  final FakeGmailAuthorizer auth;

  ProviderContainer container(WidgetTester tester) => containerOf(tester);
  Future<List<String>?> senders(WidgetTester tester) =>
      tester.runAsync(() => engine.watchUserEmailSenders().first);

  GmailState state(WidgetTester tester) =>
      container(tester).read(gmailStateProvider);
}

Future<_Rig> _open(
  WidgetTester tester, {
  bool linked = true,
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  final keys = MemoryKeyStore();
  if (linked) {
    keys.values['gmail_email'] = 'asha@example.com'.codeUnits;
    keys.values['gmail_last_sync'] =
        '${_lastSync.millisecondsSinceEpoch}'.codeUnits;
  }
  final gmail = FakeGmail();
  final auth = FakeGmailAuthorizer();
  final engine = await openEngine(tester);
  await ProfileRig(FakeApi()).pump(
    tester,
    engine,
    location: '/settings/email',
    keys: keys,
    size: size,
    textScale: textScale,
    overrides: [
      gmailAuthorizerProvider.overrideWithValue(auth),
      gmailHttpClientProvider.overrideWithValue(gmail.client),
    ],
  );
  return _Rig(engine, keys, gmail, auth);
}

Finder _button(String label) => find.widgetWithText(FincyButton, label);

Future<void> _real(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 100)),
  );
  await tester.pumpAndSettle();
}

class _Loading extends GmailController {
  @override
  GmailState build() => const GmailLoading();
}

void main() {
  shellTest('while the link state loads there is no Link Gmail', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await ProfileRig(FakeApi()).pump(
      tester,
      engine,
      location: '/settings/email',
      overrides: [gmailStateProvider.overrideWith(_Loading.new)],
    );
    expect(find.text('Checking your Gmail link'), findsOneWidget);
    expect(_button('Link Gmail'), findsNothing);
  });

  group('not linked', () {
    shellTest('shows the disclosure and links', (tester) async {
      final rig = await _open(tester, linked: false);
      expect(
        find.textContaining('Only bank and card alert emails'),
        findsOneWidget,
      );
      expect(find.textContaining('never leaves it'), findsOneWidget);
      await tester.tap(_button('Link Gmail'));
      await _real(tester);
      expect(rig.auth.links, 1);
      expect(rig.state(tester), isNot(isA<NotLinked>()));
    });

    shellTest('a failed link shows a message', (tester) async {
      final rig = await _open(tester, linked: false);
      rig.auth.linkError = StateError('x');
      await tester.tap(_button('Link Gmail'));
      await _real(tester);
      expect(find.text('That did not work. Try again.'), findsOneWidget);
    });
  });

  group('linked', () {
    shellTest('shows the address and the last sync', (tester) async {
      await _open(tester);
      expect(find.text('Linked: asha@example.com'), findsOneWidget);
      expect(find.text('Last synced 6 Dec 2026'), findsOneWidget);
      expect(find.text('No senders added.'), findsOneWidget);
    });

    shellTest('never synced says so', (tester) async {
      final rig = await _open(tester);
      rig
          .container(tester)
          .read(gmailStateProvider.notifier)
          .set(const Linked('asha@example.com', null));
      await tester.pumpAndSettle();
      expect(find.text('Not synced yet'), findsOneWidget);
    });

    shellTest('sync now runs a catch-up', (tester) async {
      final rig = await _open(tester);
      await tester.tap(_button('Sync now'));
      await _real(tester);
      expect(rig.gmail.catchUps, hasLength(1));
      expect(rig.state(tester), isA<Linked>());
    });

    shellTest('syncing shows progress and disables Sync now', (tester) async {
      final rig = await _open(tester);
      rig
          .container(tester)
          .read(gmailStateProvider.notifier)
          .set(Syncing('asha@example.com', _lastSync, 42));
      await tester.pump();
      expect(find.text('Reading bank emails: 42 so far'), findsOneWidget);
      expect(tester.widget<FincyButton>(_button('Sync now')).onPressed, isNull);
    });

    shellTest('a revoked consent offers Reconnect Gmail', (tester) async {
      final rig = await _open(tester);
      rig
          .container(tester)
          .read(gmailStateProvider.notifier)
          .set(NeedsReconnect('asha@example.com', _lastSync));
      await tester.pumpAndSettle();
      expect(find.textContaining('Gmail access has ended'), findsOneWidget);
      // The Settings row says so too.
      GoRouter.of(
        tester.element(find.text('Reconnect Gmail').first),
      ).go('/settings');
      await tester.pumpAndSettle();
      await see(tester, find.text('Reconnect Gmail'));
      expect(find.text('Linked'), findsNothing);
      GoRouter.of(
        tester.element(find.text('Reconnect Gmail')),
      ).go('/settings/email');
      await tester.pumpAndSettle();
      expect(_button('Sync now'), findsNothing);
      await tester.tap(_button('Reconnect Gmail'));
      await _real(tester);
      expect(rig.auth.links, 1);
    });

    shellTest('a Gmail the app cannot use is not a reconnect', (tester) async {
      final rig = await _open(tester);
      rig
          .container(tester)
          .read(gmailStateProvider.notifier)
          .set(Unreachable('asha@example.com', _lastSync));
      await tester.pumpAndSettle();
      expect(find.textContaining("can't be reached right now"), findsOneWidget);
      expect(_button('Reconnect Gmail'), findsNothing);
      expect(_button('Sync now'), findsOneWidget);
    });

    shellTest('offline says it will retry', (tester) async {
      final rig = await _open(tester);
      rig
          .container(tester)
          .read(gmailStateProvider.notifier)
          .set(Offline('asha@example.com', _lastSync));
      await tester.pumpAndSettle();
      expect(find.textContaining('Could not reach Gmail'), findsOneWidget);
    });
  });

  group('senders', () {
    shellTest('add sender validates address', (tester) async {
      final rig = await _open(tester);
      await see(tester, find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'not an address');
      await tester.tap(find.byTooltip('Add'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Enter an address like'), findsOneWidget);
      expect(await rig.senders(tester), isEmpty);

      await tester.enterText(find.byType(TextField), 'Alerts@MyBank.com');
      await tester.tap(find.byTooltip('Add'));
      await _real(tester);
      expect(find.textContaining('Enter an address like'), findsNothing);
      expect(find.text('alerts@mybank.com'), findsOneWidget);
      expect(await rig.senders(tester), ['alerts@mybank.com']);
      // The new sender is read back over the whole 12 months.
      expect(rig.keys.values['gmail_last_sync'], isNotEmpty);
      expect(rig.gmail.lists, isNotEmpty);
    });

    shellTest('the keyboard action adds the sender too', (tester) async {
      final rig = await _open(tester);
      await see(tester, find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'a@b.co');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await _real(tester);
      expect(await rig.senders(tester), ['a@b.co']);
    });

    shellTest('remove sender', (tester) async {
      final rig = await _open(tester);
      await see(tester, find.byType(TextField));
      await tester.runAsync(() => rig.engine.addEmailSender('a@b.co'));
      await _real(tester);
      await see(tester, find.text('a@b.co'));
      expect(find.text('a@b.co'), findsOneWidget);
      await tester.tap(find.byTooltip('Remove a@b.co'));
      await _real(tester);
      expect(find.text('a@b.co'), findsNothing);
      expect(await rig.senders(tester), isEmpty);
    });
  });

  group('unlink', () {
    shellTest('removes email-only transactions when ticked', (tester) async {
      final rig = await _open(tester);
      await tester.runAsync(
        () => rig.engine.ingestEmails([emailOf('m1', debitBody)]),
      );
      await see(tester, _button('Unlink Gmail'));
      await tester.tap(_button('Unlink Gmail'));
      await tester.pumpAndSettle();
      expect(find.text('Unlink Gmail?'), findsOneWidget);
      await tester.tap(
        find.text('Also remove transactions found only in email'),
      );
      await tester.pumpAndSettle();
      await tester.tap(_button('Unlink'));
      await _real(tester);
      expect(rig.auth.revokes, 1);
      expect(rig.state(tester), isA<NotLinked>());
      expect(
        await tester.runAsync(() => rig.engine.watchLedger().first),
        isEmpty,
      );
      expect(_button('Link Gmail'), findsOneWidget);
    });

    shellTest('the box itself ticks the removal', (tester) async {
      final rig = await _open(tester);
      await tester.runAsync(
        () => rig.engine.ingestEmails([emailOf('m1', debitBody)]),
      );
      await see(tester, _button('Unlink Gmail'));
      await tester.tap(_button('Unlink Gmail'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FincyCheck));
      await tester.pumpAndSettle();
      expect(tester.widget<FincyCheck>(find.byType(FincyCheck)).value, isTrue);
      await tester.tap(_button('Unlink'));
      await _real(tester);
      expect(
        await tester.runAsync(() => rig.engine.watchLedger().first),
        isEmpty,
      );
    });

    shellTest('keeps transactions by default', (tester) async {
      final rig = await _open(tester);
      await tester.runAsync(
        () => rig.engine.ingestEmails([emailOf('m1', debitBody)]),
      );
      await see(tester, _button('Unlink Gmail'));
      await tester.tap(_button('Unlink Gmail'));
      await tester.pumpAndSettle();
      await tester.tap(_button('Unlink'));
      await _real(tester);
      expect(rig.state(tester), isA<NotLinked>());
      expect(
        await tester.runAsync(() => rig.engine.watchLedger().first),
        hasLength(1),
      );
    });

    shellTest('an unconfirmed revoke tells the user to finish it', (
      tester,
    ) async {
      final rig = await _open(tester);
      rig.auth.revoked = false;
      await see(tester, _button('Unlink Gmail'));
      await tester.tap(_button('Unlink Gmail'));
      await tester.pumpAndSettle();
      await tester.tap(_button('Unlink'));
      await _real(tester);
      await tester.pump();
      expect(rig.state(tester), isA<NotLinked>());
      // The Unlink screen may show Google's picker: the interactive revoke.
      expect(rig.auth.revokes, 1);
      expect(
        find.textContaining('myaccount.google.com/permissions'),
        findsOneWidget,
      );
    });

    shellTest('staying linked changes nothing', (tester) async {
      final rig = await _open(tester);
      await see(tester, _button('Unlink Gmail'));
      await tester.tap(_button('Unlink Gmail'));
      await tester.pumpAndSettle();
      await tester.tap(_button('Keep linked'));
      await tester.pumpAndSettle();
      expect(rig.auth.revokes, 0);
      expect(rig.state(tester), isNot(isA<NotLinked>()));
    });
  });

  group('layout', () {
    shellTest('long sender wraps and the note shows', (tester) async {
      const long = 'credit_cards_statements_alerts@icicibank.com';
      final rig = await _open(tester, size: const Size(320, 568), textScale: 2);
      await tester.runAsync(() => rig.engine.addEmailSender(long));
      await _real(tester);
      await see(tester, find.text(long));
      expect(tester.takeException(), isNull);
      final title = tester.widget<Text>(find.text(long));
      expect(title.maxLines, isNull);
      expect(
        find.textContaining('Fincy reads mail from these senders'),
        findsOneWidget,
      );
    });

    for (final linked in [true, false]) {
      shellTest('fits 320 dp at 200% text (linked: $linked)', (tester) async {
        await _open(
          tester,
          linked: linked,
          size: const Size(320, 568),
          textScale: 2,
        );
        expect(tester.takeException(), isNull);
      });
    }
  });
}
