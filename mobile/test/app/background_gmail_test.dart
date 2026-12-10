import 'dart:async';

import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/catch_up.dart';
import 'package:fincy/app/clock.dart';
import 'package:fincy/app/gmail/gmail_client.dart';
import 'package:fincy/app/gmail/gmail_providers.dart';
import 'package:fincy/app/gmail/gmail_state.dart';
import 'package:fincy/app/gmail/gmail_sync.dart';
import 'package:fincy/app/import_controller.dart';
import 'package:fincy/app/notification_ingest.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/alerts/payment_alerts.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../support/fake_host_api.dart';
import '../support/gmail_fakes.dart';
import '../support/memory_key_store.dart';
import '../support/shell_harness.dart';

/// `CatchUp.background()` also catches up a linked Gmail mailbox (#159): the
/// same poll the open app runs, with a silent token only and no screen.
final _now = DateTime.utc(2026, 12, 8, 6);

class _Import extends ImportController {
  int runs = 0;

  @override
  Future<void> requestRun() async => runs++;
}

class _Access extends NotificationAccess {
  int syncs = 0;

  @override
  Future<void> requestSync() async => syncs++;
}

class _Alerts extends PaymentAlerts {
  _Alerts(super.ref, this.log);

  final List<String> log;

  @override
  Future<void> sync() async => log.add('sync');
}

void main() {
  late FincyEngine engine;
  late MemoryKeyStore keys;
  late FakeGmail gmail;
  late FakeGmailAuthorizer auth;
  late FakeHostApi host;
  late _Import import;
  late _Access access;
  late List<String> log;

  ProviderContainer open({AuthState state = const Ready()}) {
    import = _Import();
    access = _Access();
    final c = ProviderContainer(
      overrides: [
        initialAuthStateProvider.overrideWithValue(state),
        engineProvider.overrideWithValue(engine),
        keyStoreProvider.overrideWithValue(keys),
        hostApiProvider.overrideWithValue(host),
        nowProvider.overrideWithValue(_now),
        clockSourceProvider.overrideWithValue(() => _now),
        importControllerProvider.overrideWith(() => import),
        notificationAccessProvider.overrideWith(() => access),
        paymentAlertsProvider.overrideWith((ref) => _Alerts(ref, log)),
        gmailAuthorizerProvider.overrideWithValue(auth),
        gmailClientProvider.overrideWithValue(
          GmailClient(gmail.client, delay: (_) async {}),
        ),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<void> link(
    ProviderContainer c, {
    bool firstRunDone = true,
    bool rescanned = true,
  }) async {
    await c.read(gmailStoreProvider).saveEmail('asha@example.com');
    if (firstRunDone) await c.read(gmailStoreProvider).saveLastSync(_now);
    if (rescanned) await engine.markEmailRescanned();
    // The store read that ends the loading state.
    c.read(gmailStateProvider);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
  }

  setUp(() async {
    engine = await openMemoryEngine();
    keys = MemoryKeyStore();
    gmail = FakeGmail();
    auth = FakeGmailAuthorizer();
    host = FakeHostApi();
    log = [];
  });
  tearDown(() => engine.close());

  test('a linked mailbox with a token: the new bank mail is ingested, then '
      'the alerts sync', () async {
    final c = open();
    await link(c);
    gmail.add(gmailMessage('m1', plain: debitBody));
    expect(await c.read(catchUpProvider).background(), isTrue);
    expect(import.runs, 1);
    expect(access.syncs, 1);
    expect(await engine.watchLedger().first, hasLength(1));
    expect(log, ['sync']);
    expect(host.alertCalls, ['acquire:15000', 'release']);
    expect(auth.links, 0, reason: 'never a screen');
  });

  test('Gmail not linked: no Gmail call, the local read still runs', () async {
    final c = open();
    await c.read(catchUpProvider).background();
    expect(gmail.requests, isEmpty);
    expect(auth.tokenRequests, 0);
    expect(import.runs, 1);
    expect(log, ['sync']);
  });

  test('no silent token: the local read and the alerts sync still run, '
      'nothing throws', () async {
    final c = open();
    await link(c);
    auth.token = null;
    final before = c.read(gmailStateProvider);
    expect(before, isA<Linked>());
    expect(await c.read(catchUpProvider).background(), isTrue);
    expect(await c.read(catchUpProvider).background(), isTrue);
    expect(c.read(gmailStateProvider), same(before), reason: 'no Reconnect');
    expect(auth.tokenRequests, 2);
    expect(gmail.requests, isEmpty);
    expect(import.runs, 2);
    expect(log, ['sync', 'sync']);
  });

  test(
    'a quota stop pauses Gmail: the next background read skips it',
    () async {
      final c = open();
      await link(c);
      gmail.historyId = 'h2';
      gmail.override = (_) => http.Response('', 429);
      await c.read(catchUpProvider).background();
      final asked = gmail.requests.length;
      expect(asked, greaterThan(0));
      await c.read(catchUpProvider).background();
      expect(gmail.requests, hasLength(asked));
      expect(import.runs, 2);
      expect(log, ['sync', 'sync']);
    },
  );

  test('signed out: nothing runs, no Gmail call', () async {
    final c = open(state: const SignedOut());
    await link(c);
    expect(await c.read(catchUpProvider).background(), isFalse);
    expect(import.runs, 0);
    expect(auth.tokenRequests, 0);
    expect(gmail.requests, isEmpty);
    expect(log, isEmpty);
  });

  test('Gmail throws: the read completes, alerts sync, no error', () async {
    final c = open();
    await link(c);
    auth.tokenError = StateError('plugin broke');
    expect(await c.read(catchUpProvider).background(), isTrue);
    expect(import.runs, 1);
    expect(log, ['sync']);
    auth.tokenError = null;
    gmail.override = (_) => throw http.ClientException('offline');
    expect(await c.read(catchUpProvider).background(), isTrue);
    expect(log, ['sync', 'sync']);
  });

  test('another mailbox, or no change in the history: nothing is read, the '
      'state stays', () async {
    final c = open();
    await link(c);
    final before = c.read(gmailStateProvider);
    gmail.profile = 'other@example.com';
    await c.read(catchUpProvider).background();
    expect(gmail.lists, isEmpty);
    expect(c.read(gmailStateProvider), same(before));
    gmail.profile = 'asha@example.com';
    await c.read(gmailStoreProvider).saveHistoryId('h1');
    await c.read(catchUpProvider).background();
    expect(gmail.lists, isEmpty);
  });

  test('a successful background catch-up shows no state and saves the '
      'history id', () async {
    final c = open();
    await link(c);
    final states = <GmailState>[];
    c.listen(gmailStateProvider, (_, n) => states.add(n));
    gmail.add(gmailMessage('m1', plain: debitBody));
    await c.read(catchUpProvider).background();
    expect(await engine.watchLedger().first, hasLength(1));
    expect(states, isEmpty);
    expect(await c.read(gmailStoreProvider).historyId(), 'h1');
  });

  test('a token Gmail refuses is dropped, the state stays', () async {
    final c = open();
    await link(c);
    final before = c.read(gmailStateProvider);
    gmail.override = (_) => http.Response('{}', 401);
    await c.read(catchUpProvider).background();
    expect(auth.invalidated, ['tok']);
    expect(c.read(gmailStateProvider), same(before));
  });

  test('a failing invalidate does not throw', () async {
    final c = open();
    await link(c);
    gmail.override = (_) => http.Response('{}', 401);
    auth.invalidateError = StateError('x');
    expect(await c.read(catchUpProvider).background(), isTrue);
  });

  test('no finished first run: no backfill, nothing is read', () async {
    final c = open();
    await link(c, firstRunDone: false);
    gmail.add(gmailMessage('m1', plain: debitBody));
    await c.read(catchUpProvider).background();
    expect(gmail.lists, isEmpty);
    expect(await engine.watchLedger().first, isEmpty);
    expect(await c.read(gmailStoreProvider).lastSync(), isNull);
  });

  test(
    'a newer bundle that wants a rescan: no rescan in the background',
    () async {
      final c = open();
      await link(c, rescanned: false);
      gmail.add(gmailMessage('m1', plain: debitBody));
      await c.read(catchUpProvider).background();
      expect(gmail.lists, isEmpty);
      expect(await engine.emailNeedsRescan(), isTrue);
    },
  );

  test('a foreground catch-up waits for a background one and then runs its '
      'own, showing its state', () async {
    final c = open();
    await link(c);
    final gate = Completer<void>();
    gmail.hold = (u) =>
        u.pathSegments.last == 'messages' ? gate.future : Future.value();
    final bg = c.read(catchUpProvider).background();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(gmail.lists, isNotEmpty, reason: 'the background run is going');
    final fg = c.read(gmailSyncProvider).catchUp();
    gate.complete();
    await bg;
    await fg;
    expect(c.read(gmailStateProvider), isA<Linked>());
    expect((c.read(gmailStateProvider) as Linked).lastSync, _now);
  });
}
