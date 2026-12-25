import 'dart:async';

import 'package:fincy/app/ledger_writes.dart';
import 'package:fincy/app/clock.dart';
import 'package:fincy/app/gmail/gmail_authorizer.dart';
import 'package:fincy/app/gmail/gmail_client.dart';
import 'package:fincy/app/gmail/gmail_link.dart';
import 'package:fincy/app/gmail/gmail_providers.dart';
import 'package:fincy/app/gmail/gmail_state.dart';
import 'package:fincy/app/gmail/gmail_sync.dart';
import 'package:fincy/app/import_controller.dart';
import 'package:fincy/app/local_data.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/fake_host_api.dart';
import '../../support/gmail_fakes.dart';
import '../../support/memory_key_store.dart';
import '../../support/shell_harness.dart';

final _now = DateTime.utc(2026, 12, 8, 6);

class _BrokenKeys extends MemoryKeyStore {
  @override
  Future<List<int>?> read(String name) => Future.error(StateError('x'));
}

void main() {
  late FincyEngine engine;
  late MemoryKeyStore keys;
  late FakeGmail gmail;
  late FakeGmailAuthorizer auth;
  late ProviderContainer container;
  late List<Duration> waits;
  late DateTime clockNow;

  ProviderContainer open() {
    final c = ProviderContainer(
      overrides: [
        engineProvider.overrideWithValue(engine),
        keyStoreProvider.overrideWithValue(keys),
        nowProvider.overrideWithValue(_now),
        clockSourceProvider.overrideWithValue(() => clockNow),
        gmailAuthorizerProvider.overrideWithValue(auth),
        gmailClientProvider.overrideWithValue(
          GmailClient(gmail.client, delay: (d) async => waits.add(d)),
        ),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  GmailState state() => container.read(gmailStateProvider);
  GmailSync sync() => container.read(gmailSyncProvider);

  Future<void> linkStore({DateTime? lastSync}) async {
    final store = container.read(gmailStoreProvider);
    await store.saveEmail('asha@example.com');
    if (lastSync != null) {
      await store.saveLastSync(lastSync);
      // That earlier run read the whole window with this bundle.
      await engine.markEmailRescanned();
    }
  }

  setUp(() async {
    engine = await openMemoryEngine();
    keys = MemoryKeyStore();
    gmail = FakeGmail();
    auth = FakeGmailAuthorizer();
    waits = [];
    clockNow = _now;
    container = open();
    // The store read that ends the loading state.
    container.read(gmailStateProvider);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
  });
  tearDown(() => engine.close());

  Future<List<LedgerEntry>> ledger() => engine.watchLedger().first;

  test('nothing happens while no account is linked', () async {
    await sync().catchUp();
    expect(state(), isA<NotLinked>());
    expect(gmail.requests, isEmpty);
  });

  test('link stores address and starts backfill', () async {
    gmail.add(gmailMessage('m1', plain: debitBody));
    final linked = await container.read(gmailLinkProvider).link();
    expect(linked, isTrue);
    expect(
      await container.read(gmailStoreProvider).email(),
      'asha@example.com',
    );
    await sync().catchUp();
    expect(state(), isA<Linked>());
    expect((state() as Linked).lastSync, _now);
    final rows = await ledger();
    expect(rows, hasLength(1));
    expect(rows.single.amount, Paise(49900));
  });

  test('query contains bundled and user senders and after', () async {
    await engine.addEmailSender('Rent@Landlord.in');
    await linkStore();
    await sync().catchUp();
    final q = gmail.lists.first.queryParameters['q']!;
    expect(q, contains('hdfcbank.net'));
    // A `@domain` entry loses its `@`; an exact address keeps it.
    expect(q, contains(' OR alerts.sbi.co.in'));
    expect(q, contains('donotreply.sbiatm@alerts.sbi.co.in'));
    // A long sender list needs more than one query.
    expect(
      gmail.lists.map((u) => u.queryParameters['q']).join(' '),
      contains('rent@landlord.in'),
    );
    expect(q, contains(' OR '));
    final after =
        _now.subtract(gmailBackfillWindow).millisecondsSinceEpoch ~/ 1000;
    expect(q, endsWith(' after:$after'));
  });

  test('long sender list splits queries', () {
    final senders = [
      for (var i = 0; i < 30; i++) 'alerts$i@bank-number-$i.example.com',
    ];
    final queries = gmailQueries(senders, _now, maxLength: 300);
    expect(queries.length, greaterThan(1));
    expect(queries.every((q) => q.length <= 300), isTrue);
    final all = queries.join(' ');
    for (final s in senders) {
      expect(all, contains(s));
    }
    expect(gmailQueries(const [], _now), isEmpty);
  });

  test('a long list sends several list calls and dedupes ids', () async {
    for (var i = 0; i < 80; i++) {
      await engine.addEmailSender(
        'a$i@long-sender-domain-number-$i.example.com',
      );
    }
    await linkStore();
    gmail.add(gmailMessage('m1', plain: debitBody));
    await sync().catchUp();
    expect(gmail.lists.length, greaterThan(1));
    final gets = gmail.requests.where((u) => u.pathSegments.last == 'm1');
    expect(gets, hasLength(1));
  });

  test('backfill reads every page and ingests the mail', () async {
    for (var i = 0; i < 120; i++) {
      gmail.add(gmailMessage('m$i', plain: 'Newsletter number $i', at: _now));
    }
    await linkStore();
    final seen = <int>[];
    container.listen(gmailStateProvider, (_, s) {
      if (s is Syncing) seen.add(s.fetched);
    });
    await sync().catchUp();
    expect(seen.last, 120);
    expect(gmail.catchUps, hasLength(2));
    expect(gmail.catchUps.last.queryParameters['pageToken'], isNotNull);
  });

  test('catch-up resumes from last sync minus ten minutes', () async {
    final last = DateTime.utc(2026, 12, 6, 12);
    await linkStore(lastSync: last);
    await sync().catchUp();
    final q = gmail.lists.first.queryParameters['q']!;
    final after = last.subtract(gmailOverlap).millisecondsSinceEpoch ~/ 1000;
    expect(q, endsWith(' after:$after'));
    expect((state() as Linked).lastSync, _now);
    expect(await container.read(gmailStoreProvider).lastSync(), _now);
  });

  test('a newer bundle reads the whole window again, once', () async {
    final store = container.read(gmailStoreProvider);
    await store.saveEmail('asha@example.com');
    await store.saveLastSync(DateTime.utc(2026, 12, 6, 12));
    await sync().catchUp();
    final whole = _now.subtract(gmailBackfillWindow).millisecondsSinceEpoch;
    expect(
      gmail.lists.first.queryParameters['q'],
      endsWith(' after:${whole ~/ 1000}'),
    );
    expect(await engine.emailNeedsRescan(), isFalse);

    final before = gmail.lists.length;
    await sync().catchUp();
    final after = _now.subtract(gmailOverlap).millisecondsSinceEpoch ~/ 1000;
    expect(
      gmail.lists.skip(before).first.queryParameters['q'],
      endsWith(' after:$after'),
    );
  });

  test('a full read that does not finish leaves the bundle unread', () async {
    final store = container.read(gmailStoreProvider);
    await store.saveEmail('asha@example.com');
    await store.saveLastSync(DateTime.utc(2026, 12, 6, 12));
    auth.token = null;
    await sync().catchUp();
    expect(await engine.emailNeedsRescan(), isTrue);
  });

  test('a catch-up classifies once at its end, not per page', () async {
    await linkStore(lastSync: _now.subtract(const Duration(hours: 1)));
    gmail.add(gmailMessage('m0', plain: debitBody, at: _now));
    for (var i = 1; i < 120; i++) {
      gmail.add(gmailMessage('m$i', plain: 'Newsletter $i', at: _now));
    }
    final gate = Completer<void>();
    final atPageTwo = Completer<void>();
    gmail.hold = (u) async {
      // The 101st mail is on page two: page one is already ingested.
      if (u.pathSegments.last == 'm100') {
        atPageTwo.complete();
        await gate.future;
      }
    };
    final run = sync().catchUp();
    await atPageTwo.future;
    expect(await engine.knownEmailIds(['m0']), contains('m0'));
    expect(await engine.isSettled(), isFalse);
    gate.complete();
    await run;
    expect(await engine.isSettled(), isTrue);
    expect(await ledger(), hasLength(1));
  });

  group('mail an older bundle read', () {
    const misread = 'Rs 1,19,324.52 debited from A/c XX0000 to SAMPLE SHOP';
    const right = 'Rs 1,980.50 debited from A/c XX0000 to SAMPLE SHOP';

    /// A linked, up to date account whose mail `m1` an older bundle misread.
    Future<void> storedByOldApp() async {
      await linkStore(lastSync: _now.subtract(const Duration(hours: 1)));
      await engine.ingestEmails([emailOf('m1', misread)]);
      await engine.database.customStatement(
        'UPDATE source_events SET bundle_version = 0',
      );
      gmail.add(gmailMessage('m1', plain: right));
    }

    Future<Paise> amount() async => (await ledger()).single.amount;

    Iterable<Uri> gets() =>
        gmail.requests.where((u) => u.pathSegments.last == 'm1');

    test('is fetched again and corrected, once', () async {
      await storedByOldApp();
      // No new mail, so only the stale payment makes the poll read.
      await container.read(gmailStoreProvider).saveHistoryId('h1');
      container
          .read(gmailStateProvider.notifier)
          .set(Linked('asha@example.com', _now));
      await sync().poll();
      expect(await amount(), Paise(198050));
      await sync().catchUp();
      expect(gets(), hasLength(1));
    });

    test('is tried again after a run with no network', () async {
      await storedByOldApp();
      gmail.override = (u) =>
          u.pathSegments.last == 'm1' ? http.Response('{}', 500) : null;
      await sync().catchUp();
      expect(state(), isA<Offline>());
      expect(await amount(), Paise(11932452));
      gmail.override = null;
      await sync().poll();
      expect(await amount(), Paise(198050));
      expect(state(), isA<Linked>());
    });

    test('a mail since deleted is not asked for again', () async {
      await storedByOldApp();
      gmail.messages.remove('m1');
      await sync().catchUp();
      await sync().catchUp();
      expect(await amount(), Paise(11932452));
      expect(gets(), hasLength(1));
    });

    test('nothing is changed once the run is cancelled', () async {
      await storedByOldApp();
      gmail.hold = (u) async {
        if (u.pathSegments.last == 'm1') unawaited(sync().cancel());
      };
      await sync().catchUp();
      expect(await amount(), Paise(11932452));
      expect(await engine.staleEmailIds(), ['m1']);
    });

    test('nothing is changed once the phone is wiped', () async {
      await storedByOldApp();
      gmail.hold = (u) async {
        if (u.pathSegments.last == 'm1') {
          await blockLedgerWrites(container.read(keyStoreProvider));
        }
      };
      await sync().catchUp();
      expect(await amount(), Paise(11932452));
      expect(await engine.staleEmailIds(), ['m1']);
    });

    test('a background run leaves it for the open app', () async {
      await storedByOldApp();
      await sync().pollBackground();
      expect(await amount(), Paise(11932452));
    });
  });

  test('a catch-up that adds nothing classifies nothing', () async {
    await linkStore(lastSync: _now.subtract(const Duration(hours: 1)));
    gmail.add(gmailMessage('m1', plain: 'Newsletter', at: _now));
    await sync().catchUp();
    expect(state(), isA<Linked>());
    expect(await ledger(), isEmpty);
  });

  test('sender groups are read concurrently, at most three at once', () async {
    await linkStore(lastSync: _now.subtract(const Duration(hours: 1)));
    final senders = [
      for (var i = 0; i < 200; i++) 'alerts$i@bank-number-$i.example.com',
    ];
    for (final s in senders) {
      await engine.addEmailSender(s);
    }
    var inFlight = 0;
    var peak = 0;
    var lists = 0;
    gmail.hold = (u) async {
      if (u.pathSegments.last != 'messages') return;
      lists++;
      inFlight++;
      if (inFlight > peak) peak = inFlight;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      inFlight--;
    };
    await sync().catchUp();
    expect(lists, greaterThan(3));
    expect(peak, 3);
  });

  test('a whole sync never has more than gmailMaxInFlight requests', () async {
    await linkStore(lastSync: _now.subtract(const Duration(hours: 1)));
    for (var i = 0; i < 200; i++) {
      await engine.addEmailSender('alerts$i@bank-number-$i.example.com');
    }
    for (var i = 0; i < 60; i++) {
      gmail.add(gmailMessage('m$i', plain: 'x'));
    }
    var inFlight = 0;
    var peak = 0;
    gmail.hold = (u) async {
      inFlight++;
      if (inFlight > peak) peak = inFlight;
      await Future<void>.delayed(const Duration(milliseconds: 2));
      inFlight--;
    };
    await sync().catchUp();
    expect(peak, gmailMaxInFlight);
  });

  test('a message fetch that fails once is retried, the run ends', () async {
    await linkStore();
    gmail.add(gmailMessage('m1', plain: 'x'));
    var gets = 0;
    gmail.override = (u) {
      if (u.pathSegments.last == 'm1' && gets++ == 0) {
        throw http.ClientException('drop');
      }
      return null;
    };
    await sync().catchUp();
    expect(waits, [gmailBackoff.first]);
    expect((state() as Linked).lastSync, _now);
  });

  test('a fetch that keeps dropping saves no sync time', () async {
    await linkStore();
    gmail.add(gmailMessage('m1', plain: 'x'));
    gmail.override = (u) =>
        u.pathSegments.last == 'm1' ? throw http.ClientException('x') : null;
    await sync().catchUp();
    expect(waits, gmailBackoff);
    expect(state(), isA<Offline>());
    expect(await container.read(gmailStoreProvider).lastSync(), isNull);
  });

  test('the mailbox is verified once per session', () async {
    await linkStore(lastSync: _now.subtract(const Duration(hours: 1)));
    int profiles() =>
        gmail.requests.where((u) => u.pathSegments.last == 'profile').length;
    await sync().catchUp();
    await sync().catchUp();
    expect(profiles(), 1);
    // A refused token starts the check again; so does a cancel.
    auth.token = 'stale';
    await sync().catchUp();
    auth.token = 'tok';
    await sync().catchUp();
    expect(profiles(), greaterThan(1));
    final before = profiles();
    await sync().cancel();
    await sync().catchUp();
    expect(profiles(), before + 1);
  });

  test('revoked token asks to reconnect', () async {
    final last = DateTime.utc(2026, 12, 6);
    await linkStore(lastSync: last);
    auth.token = null;
    await sync().catchUp();
    expect(state(), isA<NeedsReconnect>());
    expect((state() as NeedsReconnect).email, 'asha@example.com');
    expect(await container.read(gmailStoreProvider).lastSync(), last);
    expect(gmail.requests, isEmpty);
  });

  test('"Sync now" shows Offline when Google cannot answer', () async {
    await linkStore(lastSync: DateTime.utc(2026, 12, 6));
    auth.tokenError = StateError('google down');
    await sync().catchUp();
    expect(state(), isA<Offline>());
  });

  test('a token that opens another mailbox reads nothing', () async {
    await linkStore();
    gmail.add(gmailMessage('m1', plain: debitBody));
    gmail.profile = 'other@example.com';
    await sync().catchUp();
    expect(state(), isA<NeedsReconnect>());
    expect(gmail.lists, isEmpty);
    expect(await ledger(), isEmpty);
  });

  test('a profile without an address reads nothing', () async {
    await linkStore();
    gmail.profile = null;
    await sync().catchUp();
    expect(state(), isA<NeedsReconnect>());
    expect(gmail.lists, isEmpty);
  });

  test('the mailbox address is compared without case', () async {
    await linkStore();
    gmail.profile = 'ASHA@Example.com';
    await sync().catchUp();
    expect(state(), isA<Linked>());
  });

  test('the mailbox is checked before any list call', () async {
    await linkStore();
    await sync().catchUp();
    expect(gmail.requests.first.path, '/gmail/v1/users/me/profile');
  });

  group('poll', () {
    GmailStore store() => container.read(gmailStoreProvider);

    Future<void> linked({String? id}) async {
      await linkStore(lastSync: DateTime.utc(2026, 12, 8));
      if (id != null) await store().saveHistoryId(id);
      container
          .read(gmailStateProvider.notifier)
          .set(Linked('asha@example.com', DateTime.utc(2026, 12, 8)));
    }

    test('no stored id: one catch-up, then the id is stored', () async {
      await linked();
      await sync().poll();
      expect(gmail.profiles, hasLength(1), reason: 'one profile call');
      expect(gmail.catchUps, hasLength(1));
      expect(await store().historyId(), 'h1');
      expect(state(), isA<Linked>());
    });

    test('the same id: no list call', () async {
      await linked(id: 'h1');
      await sync().poll();
      expect(gmail.profiles, hasLength(1));
      expect(gmail.lists, isEmpty);
    });

    test('no new mail on a later day still moves "last synced"', () async {
      await linked(id: 'h1');
      clockNow = DateTime.utc(2026, 12, 10, 6);
      await sync().poll();
      expect(gmail.lists, isEmpty);
      expect((state() as Linked).lastSync, clockNow);
      expect(await store().lastSync(), clockNow);
      // The same day again writes nothing.
      clockNow = DateTime.utc(2026, 12, 10, 9);
      await sync().poll();
      expect(await store().lastSync(), DateTime.utc(2026, 12, 10, 6));
    });

    test('a changed id: one catch-up and the new id stored', () async {
      await linked(id: 'h1');
      gmail.historyId = 'h2';
      await sync().poll();
      expect(gmail.profiles, hasLength(1), reason: 'the catch-up reuses it');
      expect(gmail.catchUps, hasLength(1));
      expect(await store().historyId(), 'h2');
    });

    test('mail that lands during the run is read by the next poll', () async {
      await linked(id: 'h1');
      gmail.historyId = 'h2';
      gmail.hold = (u) async {
        if (u.pathSegments.last == 'messages') gmail.historyId = 'h3';
      };
      await sync().poll();
      expect(await store().historyId(), 'h2', reason: 'the pre-run id');
      gmail.hold = null;
      await sync().poll();
      expect(gmail.catchUps, hasLength(2));
      expect(await store().historyId(), 'h3');
    });

    test(
      'a profile without an id catches up every time, stores none',
      () async {
        await linked();
        gmail.historyId = null;
        await sync().poll();
        await sync().poll();
        expect(gmail.catchUps, hasLength(2));
        expect(await store().historyId(), isNull);
      },
    );

    test('one missing token is a blip; two in a row show Reconnect', () async {
      await linked();
      auth.token = null;
      await sync().poll();
      expect(gmail.requests, isEmpty);
      expect(state(), isA<Linked>());
      await sync().poll();
      expect(auth.tokenRequests, 2, reason: 'the next tick asks again');
      expect(
        state(),
        isA<NeedsReconnect>()
            .having((s) => s.email, 'email', 'asha@example.com')
            .having((s) => s.lastSync, 'lastSync', DateTime.utc(2026, 12, 8)),
      );
      await sync().poll();
      expect(auth.tokenRequests, 2, reason: 'polling stopped');
      expect(gmail.requests, isEmpty);
    });

    test('a token in between resets the missing-token count', () async {
      await linked(id: 'h1');
      auth.token = null;
      await sync().poll();
      auth.token = 'tok';
      await sync().poll();
      auth.token = null;
      await sync().poll();
      expect(state(), isA<Linked>());
    });

    test('no token after an unlink changes nothing', () async {
      await linked();
      auth.token = null;
      await sync().poll();
      final poll = sync().poll();
      await sync().cancel();
      await poll;
      expect(state(), isA<Linked>());
    });

    test('a Google failure never shows Reconnect', () async {
      await linked();
      auth.tokenError = StateError('google down');
      await sync().poll();
      await sync().poll();
      expect(state(), isA<Linked>());
    });

    test('a token error is swallowed', () async {
      await linked();
      auth.tokenError = StateError('google down');
      await sync().poll();
      expect(gmail.requests, isEmpty);
      expect(state(), isA<Linked>());
    });

    test('a refused token is dropped; the next poll asks again', () async {
      await linked();
      auth.token = 'stale';
      await sync().poll();
      expect(auth.invalidated, ['stale']);
      expect(gmail.lists, isEmpty);
      expect(state(), isA<Linked>());
    });

    test('another mailbox: Reconnect, nothing is read', () async {
      await linked();
      gmail.profile = 'other@example.com';
      await sync().poll();
      expect(gmail.lists, isEmpty);
      expect(await store().historyId(), isNull);
      expect(state(), isA<NeedsReconnect>());
      await sync().poll();
      expect(gmail.profiles, hasLength(1), reason: 'polling stopped');
    });

    test('a profile without an address: Reconnect too', () async {
      await linked();
      gmail.profile = null;
      await sync().poll();
      expect(gmail.lists, isEmpty);
      expect(state(), isA<NeedsReconnect>());
    });

    test('another mailbox after an unlink changes nothing', () async {
      await linked();
      gmail.profile = 'other@example.com';
      gmail.hold = (u) => u.pathSegments.last == 'profile'
          ? Future.delayed(Duration.zero)
          : Future.value();
      final poll = sync().poll();
      await sync().cancel();
      await poll;
      expect(state(), isA<Linked>());
    });

    for (final (name, make) in <(String, GmailState Function())>[
      ('NeedsReconnect', () => const NeedsReconnect('asha@example.com', null)),
      ('NotLinked', () => const NotLinked()),
      ('Syncing', () => const Syncing('asha@example.com', null, 0)),
    ]) {
      test('$name: no call at all', () async {
        await linked();
        container.read(gmailStateProvider.notifier).set(make());
        await sync().poll();
        expect(gmail.requests, isEmpty);
        expect(auth.tokenRequests, 0);
      });
    }

    test('GmailLoading polls only when the store holds an address', () async {
      container.read(gmailStateProvider.notifier).set(const GmailLoading());
      await sync().poll();
      expect(gmail.requests, isEmpty, reason: 'nothing linked');
      await linked();
      container.read(gmailStateProvider.notifier).set(const GmailLoading());
      await sync().poll();
      expect(gmail.catchUps, hasLength(1));
    });

    test('an unreadable store is swallowed', () async {
      final c = ProviderContainer(
        overrides: [
          keyStoreProvider.overrideWithValue(_BrokenKeys()),
          clockSourceProvider.overrideWithValue(() => clockNow),
        ],
      );
      addTearDown(c.dispose);
      c.read(gmailStateProvider.notifier).set(const GmailLoading());
      await c.read(gmailSyncProvider).poll();
      expect(c.read(gmailStateProvider), isA<GmailLoading>());
    });

    test('Offline and Unreachable poll, which is how they recover', () async {
      var n = 0;
      for (final s in <GmailState>[
        const Offline('asha@example.com', null),
        const Unreachable('asha@example.com', null),
      ]) {
        gmail.requests.clear();
        gmail.historyId = 'h${n++}';
        await linked();
        container.read(gmailStateProvider.notifier).set(s);
        await sync().poll();
        expect(gmail.profiles, hasLength(1));
        expect(state(), isA<Linked>());
      }
    });

    test('a poll while a catch-up runs does not start a second read', () async {
      await linked(id: 'h0');
      final gate = Completer<void>();
      gmail.hold = (u) =>
          u.pathSegments.last == 'messages' ? gate.future : Future.value();
      final run = sync().catchUp();
      await pumpEventQueue();
      await sync().poll();
      expect(gmail.profiles, hasLength(1), reason: 'the catch-up only');
      gate.complete();
      await run;
      expect(gmail.catchUps, hasLength(1));
    });

    test('two polls at once are one', () async {
      await linked();
      await Future.wait([sync().poll(), sync().poll()]);
      expect(gmail.profiles, hasLength(1));
      expect(gmail.catchUps, hasLength(1));
    });

    test('a quota stop pauses polls for 2 minutes, then they resume', () async {
      await linked(id: 'h0');
      gmail.override = (u) =>
          u.pathSegments.last == 'profile' ? http.Response('{}', 429) : null;
      await sync().poll();
      final tried = gmail.profiles.length;
      expect(state(), isA<Linked>());

      gmail.override = null;
      clockNow = _now.add(gmailPollBackoff - const Duration(seconds: 1));
      await sync().poll();
      expect(gmail.profiles, hasLength(tried), reason: 'still paused');

      clockNow = _now.add(gmailPollBackoff);
      await sync().poll();
      expect(gmail.profiles, hasLength(tried + 1));
      expect(await store().historyId(), 'h1');
    });

    test(
      'offline is swallowed: no state change, the next poll tries',
      () async {
        await linked();
        gmail.override = (u) =>
            u.pathSegments.last == 'profile' ? http.Response('{}', 500) : null;
        await sync().poll();
        expect(state(), isA<Linked>());
        expect(gmail.lists, isEmpty);
        gmail.override = null;
        await sync().poll();
        expect(gmail.catchUps, hasLength(1));
      },
    );

    test('an unreachable network is swallowed', () async {
      await linked();
      final c = ProviderContainer(
        overrides: [
          engineProvider.overrideWithValue(engine),
          keyStoreProvider.overrideWithValue(keys),
          gmailAuthorizerProvider.overrideWithValue(auth),
          clockSourceProvider.overrideWithValue(() => clockNow),
          gmailClientProvider.overrideWithValue(
            GmailClient(
              MockClient((_) async => throw http.ClientException('down')),
              delay: (d) async {},
            ),
          ),
        ],
      );
      addTearDown(c.dispose);
      c
          .read(gmailStateProvider.notifier)
          .set(Linked('asha@example.com', DateTime.utc(2026, 12, 8)));
      await c.read(gmailSyncProvider).poll();
      expect(c.read(gmailStateProvider), isA<Linked>());
    });

    test('a failed catch-up stores no id', () async {
      await linked();
      gmail.add(gmailMessage('m1', plain: 'Newsletter'));
      gmail.override = (u) =>
          u.pathSegments.last == 'm1' ? http.Response('{}', 500) : null;
      await sync().poll();
      expect(state(), isA<Offline>());
      expect(await store().historyId(), isNull);
    });

    test('a cancelled catch-up stores no id', () async {
      await linked();
      gmail.add(gmailMessage('m1', plain: 'Newsletter'));
      final gate = Completer<void>();
      gmail.hold = (u) =>
          u.pathSegments.last == 'messages' ? gate.future : Future.value();
      final poll = sync().poll();
      await pumpEventQueue();
      final cancel = sync().cancel();
      gate.complete();
      await Future.wait([poll, cancel]);
      expect(await store().historyId(), isNull);
    });

    test('a poll that ends after an unlink stores no id', () async {
      await linked();
      final gate = Completer<void>();
      gmail.hold = (u) =>
          u.pathSegments.last == 'profile' ? gate.future : Future.value();
      final poll = sync().poll();
      await pumpEventQueue();
      await sync().cancel();
      gate.complete();
      await poll;
      expect(gmail.lists, isEmpty);
      expect(await store().historyId(), isNull);
    });
  });

  group('stored history id', () {
    test('round-trips and is cleared by clearLastSync and clear', () async {
      final store = container.read(gmailStoreProvider);
      expect(await store.historyId(), isNull);
      await store.saveHistoryId('77');
      expect(await store.historyId(), '77');
      await store.clearLastSync();
      expect(await store.historyId(), isNull);
      await store.saveHistoryId('78');
      await store.clear();
      expect(await store.historyId(), isNull);
    });

    test('a rescan clears it; unlink clears it', () async {
      final store = container.read(gmailStoreProvider);
      await linkStore(lastSync: DateTime.utc(2026, 12, 8));
      await store.saveHistoryId('77');
      await sync().rescan();
      expect(await store.historyId(), isNull);
      await store.saveHistoryId('78');
      await container.read(gmailLinkProvider).unlink(removeEmailOnly: true);
      expect(await store.historyId(), isNull);
    });
  });

  test('a token Gmail refuses is dropped and asked for once more', () async {
    await linkStore();
    auth.token = 'stale';
    await sync().catchUp();
    expect(auth.invalidated, ['stale', 'stale']);
    expect(state(), isA<NeedsReconnect>());
  });

  test('offline keeps state and retries next open', () async {
    final last = DateTime.utc(2026, 12, 6);
    await linkStore(lastSync: last);
    gmail.override = (_) => throw http.ClientException('offline');
    await sync().catchUp();
    expect(state(), isA<Offline>());
    expect(await container.read(gmailStoreProvider).lastSync(), last);
    gmail.override = null;
    await sync().catchUp();
    expect((state() as Linked).lastSync, _now);
  });

  test('a token lookup that fails counts as offline', () async {
    await linkStore();
    auth.tokenError = StateError('x');
    await sync().catchUp();
    expect(state(), isA<Offline>());
  });

  test('a server error counts as offline', () async {
    await linkStore();
    gmail.override = (_) => http.Response('', 500);
    await sync().catchUp();
    expect(state(), isA<Offline>());
  });

  test('429 backs off then stops', () async {
    final last = DateTime.utc(2026, 12, 6);
    await linkStore(lastSync: last);
    gmail.override = (_) => http.Response('', 429);
    await sync().catchUp();
    expect(waits, gmailBackoff);
    expect(state(), isA<Linked>());
    expect((state() as Linked).lastSync, last);
    expect(await container.read(gmailStoreProvider).lastSync(), last);
  });

  test('a store that fails leaves the state alone', () async {
    final failing = ProviderContainer(
      overrides: [
        engineProvider.overrideWithValue(engine),
        keyStoreProvider.overrideWithValue(_ThrowingKeys()),
        gmailAuthorizerProvider.overrideWithValue(auth),
      ],
    );
    addTearDown(failing.dispose);
    failing.read(gmailStateProvider);
    await failing.read(gmailSyncProvider).catchUp();
    await Future<void>.delayed(Duration.zero);
    expect(failing.read(gmailStateProvider), isA<NotLinked>());
  });

  test('single-flight: a second start joins the run', () async {
    await linkStore();
    final gate = Completer<void>();
    gmail.override = (u) => null;
    final held = MockClient((request) async {
      await gate.future;
      return http.Response('{}', 200);
    });
    final c = ProviderContainer(
      overrides: [
        engineProvider.overrideWithValue(engine),
        keyStoreProvider.overrideWithValue(keys),
        nowProvider.overrideWithValue(_now),
        gmailAuthorizerProvider.overrideWithValue(auth),
        gmailClientProvider.overrideWithValue(GmailClient(held)),
      ],
    );
    addTearDown(c.dispose);
    final first = c.read(gmailSyncProvider).catchUp();
    final second = c.read(gmailSyncProvider).catchUp();
    expect(identical(first, second), isTrue);
    gate.complete();
    await first;
    // A later start runs again.
    await c.read(gmailSyncProvider).catchUp();
  });

  test('unlinking mid-run stops it and keeps no sync time', () async {
    await linkStore();
    for (var i = 0; i < 3; i++) {
      gmail.add(gmailMessage('m$i', plain: 'Newsletter $i'));
    }
    final run = sync().catchUp();
    // After the first batch is read the user unlinks.
    gmail.override = (u) {
      if (u.pathSegments.last == 'm0') {
        container.read(gmailStateProvider.notifier).set(const NotLinked());
        unawaited(container.read(gmailStoreProvider).clear());
      }
      return null;
    };
    await run;
    expect(state(), isA<NotLinked>());
    expect(await container.read(gmailStoreProvider).lastSync(), isNull);
  });

  test('a rescan during a run is not lost to the old run', () async {
    await linkStore(lastSync: DateTime.utc(2026, 12, 6));
    gmail.add(gmailMessage('m1', plain: 'Newsletter'));
    final gate = Completer<void>();
    gmail.hold = (u) => u.pathSegments.last == 'messages' && !gate.isCompleted
        ? gate.future
        : Future<void>.value();
    final run = sync().catchUp();
    await pumpEventQueue();
    final again = sync().rescan();
    await pumpEventQueue();
    gate.complete();
    await run;
    await again;
    expect(gmail.catchUps, hasLength(2));
    final whole = _now.subtract(gmailBackfillWindow).millisecondsSinceEpoch;
    expect(
      gmail.lists.last.queryParameters['q'],
      endsWith(' after:${whole ~/ 1000}'),
    );
    expect(await container.read(gmailStoreProvider).lastSync(), _now);
    expect(state(), isA<Linked>());
  });

  test('unlinking during a run ingests nothing and keeps no state', () async {
    await linkStore();
    gmail.add(gmailMessage('m1', plain: debitBody));
    final gate = Completer<void>();
    gmail.hold = (u) =>
        u.pathSegments.last == 'm1' ? gate.future : Future<void>.value();
    final run = sync().catchUp();
    await pumpEventQueue();
    final unlinked = container
        .read(gmailLinkProvider)
        .unlink(removeEmailOnly: true);
    await pumpEventQueue();
    gate.complete();
    await unlinked;
    await run;
    expect(state(), isA<NotLinked>());
    expect(await container.read(gmailStoreProvider).email(), isNull);
    expect(await container.read(gmailStoreProvider).lastSync(), isNull);
    expect(await ledger(), isEmpty);
    expect(await engine.knownEmailIds(['m1']), isEmpty);
  });

  test('wiping local data stops a running sync first', () async {
    await linkStore();
    gmail.add(gmailMessage('m1', plain: debitBody));
    final gate = Completer<void>();
    gmail.hold = (u) =>
        u.pathSegments.last == 'm1' ? gate.future : Future<void>.value();
    final run = sync().catchUp();
    await pumpEventQueue();
    final wiped = wipeLocalData(container.read(Provider<Ref>((ref) => ref)));
    await pumpEventQueue();
    gate.complete();
    await wiped;
    await run;
    expect(await ledger(), isEmpty);
    expect(await container.read(gmailStoreProvider).email(), isNull);
  });

  test('a wipe ends Gmail and empties the queue before the ledger', () async {
    await engine.ingestEmails([emailOf('m1', debitBody)]);
    final order = <String>[];
    Future<String> ledgerNow() async =>
        (await engine.knownEmailIds(['m1'])).isEmpty ? 'wiped' : 'full';
    final recording = _RecordingKeys((name) async {
      if (name == 'gmail_email') order.add('gmail ${await ledgerNow()}');
    })..values['gmail_email'] = 'asha@example.com'.codeUnits;
    gmail.hold = (u) async {
      if (u.host == 'oauth2.googleapis.com') {
        order.add('revoke ${await ledgerNow()}');
      }
    };
    final c = ProviderContainer(
      overrides: [
        engineProvider.overrideWithValue(engine),
        keyStoreProvider.overrideWithValue(recording),
        gmailAuthorizerProvider.overrideWithValue(auth),
        gmailClientProvider.overrideWithValue(GmailClient(gmail.client)),
        hostApiProvider.overrideWithValue(
          _RecordingHost(() async => order.add('queue ${await ledgerNow()}')),
        ),
      ],
    );
    addTearDown(c.dispose);
    await wipeLocalData(c.read(Provider<Ref>((ref) => ref)));
    // A resume between the steps finds no link and no queue to read into
    // the fresh ledger; Google is told last.
    expect(order, ['gmail full', 'queue full', 'revoke wiped']);
    expect(c.read(gmailStateProvider), isA<NotLinked>());
  });

  test('a Gmail store that fails does not fail the wipe', () async {
    await engine.ingestEmails([emailOf('m1', debitBody)]);
    final c = ProviderContainer(
      overrides: [
        engineProvider.overrideWithValue(engine),
        keyStoreProvider.overrideWithValue(_NoGmailKeys()),
        gmailAuthorizerProvider.overrideWithValue(auth),
        hostApiProvider.overrideWithValue(FakeHostApi()),
      ],
    );
    addTearDown(c.dispose);
    await wipeLocalData(c.read(Provider<Ref>((ref) => ref)));
    expect(await engine.knownEmailIds(['m1']), isEmpty);
    expect(auth.tokenRequests, 0);
  });

  test('a second run does not fetch mail already read', () async {
    await linkStore();
    // Gmail lists 100 ids a page: the first page is read, the second fails.
    for (var i = 0; i < 101; i++) {
      gmail.add(
        gmailMessage(
          'm$i',
          plain: debitBody
              .replaceFirst('499.00', '${100 + i}.00')
              .replaceFirst('634512345678', '634512345${600 + i}'),
        ),
      );
    }
    gmail.override = (u) =>
        u.pathSegments.last == 'm100' ? http.Response('{}', 500) : null;
    await sync().catchUp();
    expect(state(), isA<Offline>());
    expect(await ledger(), hasLength(100));

    gmail.override = null;
    gmail.requests.clear();
    await sync().catchUp();
    final fetched = [
      for (final u in gmail.requests)
        if (!{'messages', 'profile'}.contains(u.pathSegments.last))
          u.pathSegments.last,
    ];
    expect(fetched, ['m100']);
    expect(await ledger(), hasLength(101));
  });

  test('the first run holds the totals from its first new row to its end '
      '(#131)', () async {
    await linkStore();
    gmail.add(gmailMessage('m1', plain: debitBody));
    final gate = Completer<void>();
    gmail.hold = (u) =>
        u.pathSegments.last == 'm1' ? gate.future : Future<void>.value();
    final seen = <bool>[];
    final sub = engine.watchSettled().listen(seen.add);
    final run = sync().catchUp();
    await pumpEventQueue();
    // Nothing written yet: the totals on screen stay as they are.
    expect(await engine.isSettled(), isTrue);
    gate.complete();
    await run;
    await pumpEventQueue();
    await sub.cancel();
    expect(seen, contains(false));
    expect(await engine.isSettled(), isTrue);
    expect(await ledger(), hasLength(1));
  });

  test('a run that fails still ends the unsettled hold', () async {
    await linkStore();
    gmail.add(gmailMessage('m1', plain: debitBody));
    gmail.override = (u) =>
        u.pathSegments.last == 'm1' ? http.Response('{}', 500) : null;
    await sync().catchUp();
    expect(state(), isA<Offline>());
    expect(await engine.isSettled(), isTrue);
  });

  test('a catch-up leaves the totals settled', () async {
    await linkStore(lastSync: DateTime.utc(2026, 12, 6));
    gmail.add(gmailMessage('m1', plain: debitBody));
    final gate = Completer<void>();
    gmail.hold = (u) =>
        u.pathSegments.last == 'm1' ? gate.future : Future<void>.value();
    final run = sync().catchUp();
    await pumpEventQueue();
    expect(await engine.isSettled(), isTrue);
    gate.complete();
    await run;
    expect(await ledger(), hasLength(1));
  });

  test('mail is ingested once per list page, not per fetch batch', () async {
    await linkStore(lastSync: DateTime.utc(2026, 12, 6));
    for (var i = 0; i < 10; i++) {
      gmail.add(
        gmailMessage(
          'm$i',
          plain: debitBody
              .replaceFirst('499.00', '${100 + i}.00')
              .replaceFirst('634512345678', '63451234567$i'),
        ),
      );
    }
    final gate = Completer<void>();
    gmail.hold = (u) =>
        u.pathSegments.last == 'm9' ? gate.future : Future<void>.value();
    final run = sync().catchUp();
    await pumpEventQueue(times: 100);
    // The first 8 are fetched; none is ingested before the page is.
    expect(await engine.knownEmailIds(['m0']), isEmpty);
    gate.complete();
    await run;
    expect(await engine.knownEmailIds(['m0', 'm9']), {'m0', 'm9'});
  });

  test('a disabled Gmail API is not a reconnect loop', () async {
    await linkStore();
    gmail.override = (_) => http.Response(
      '{"error":{"errors":[{"reason":"accessNotConfigured"}]}}',
      403,
    );
    await sync().catchUp();
    expect(state(), isA<Unreachable>());
    expect(auth.invalidated, isEmpty);
    expect(gmail.requests, hasLength(1));
  });

  test('the state loads from the store at start', () async {
    await linkStore(lastSync: _now);
    final fresh = open();
    expect(fresh.read(gmailStateProvider), isA<GmailLoading>());
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    final s = fresh.read(gmailStateProvider);
    expect(s, isA<Linked>());
    expect((s as Linked).email, 'asha@example.com');
  });

  test('no link, or an unreadable store, ends loading as not linked', () async {
    final none = open();
    expect(none.read(gmailStateProvider), isA<GmailLoading>());
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(none.read(gmailStateProvider), isA<NotLinked>());

    final broken = ProviderContainer(
      overrides: [keyStoreProvider.overrideWithValue(_ThrowingKeys())],
    );
    addTearDown(broken.dispose);
    broken.read(gmailStateProvider);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(broken.read(gmailStateProvider), isA<NotLinked>());
  });

  test('a message that cannot be read is skipped', () async {
    await linkStore();
    gmail.order.add('gone');
    gmail.override = (u) => u.pathSegments.last == 'gone'
        ? http.Response(
            '{"id":"gone","internalDate":"1","payload":{"headers":[]}}',
            200,
          )
        : null;
    await sync().catchUp();
    expect(state(), isA<Linked>());
    expect(await ledger(), isEmpty);
  });

  test('the real providers build without touching a plugin', () {
    final plain = ProviderContainer();
    addTearDown(plain.dispose);
    expect(plain.read(gmailAuthorizerProvider), isA<GmailAuthorizer>());
    expect(plain.read(gmailHttpClientProvider), isA<http.Client>());
  });

  group('unlink', () {
    test('revokes, clears state and removes email-only rows', () async {
      gmail.add(gmailMessage('m1', plain: debitBody));
      await container.read(gmailLinkProvider).link();
      await sync().catchUp();
      expect(await ledger(), hasLength(1));
      await container.read(gmailLinkProvider).unlink(removeEmailOnly: true);
      expect(gmail.revoked, ['tok']);
      expect(state(), isA<NotLinked>());
      expect(await container.read(gmailStoreProvider).email(), isNull);
      expect(await container.read(gmailStoreProvider).lastSync(), isNull);
      expect(await ledger(), isEmpty);
    });

    test(
      'keeping the transactions still forgets mail that was not one',
      () async {
        gmail.add(gmailMessage('m1', plain: debitBody));
        gmail.add(
          gmailMessage(
            'odd',
            plain:
                'UPI Payment of Rs. 105 to ACME has failed. Any debited amount '
                'has been refunded to A/c XX4321.',
          ),
        );
        await container.read(gmailLinkProvider).link();
        await sync().catchUp();
        expect(await engine.knownEmailIds(['m1', 'odd']), {'m1', 'odd'});
        await container.read(gmailLinkProvider).unlink(removeEmailOnly: false);
        // The kept row keeps its message id; nothing else of the mailbox stays.
        expect(await engine.knownEmailIds(['m1', 'odd']), {'m1'});
        expect(await ledger(), hasLength(1));
      },
    );

    test('keeps the transactions when asked, even if revoke fails', () async {
      gmail.add(gmailMessage('m1', plain: debitBody));
      await container.read(gmailLinkProvider).link();
      await sync().catchUp();
      gmail.override = (u) => u.host == 'oauth2.googleapis.com'
          ? throw http.ClientException('offline')
          : null;
      final revoked = await container
          .read(gmailLinkProvider)
          .unlink(removeEmailOnly: false);
      expect(revoked, isFalse);
      expect(state(), isA<NotLinked>());
      expect(await ledger(), hasLength(1));
    });

    test('without a screen it never shows Google\'s picker', () async {
      await container.read(gmailLinkProvider).link();
      final revoked = await container
          .read(gmailLinkProvider)
          .unlink(removeEmailOnly: false);
      expect(revoked, isTrue);
      expect(auth.revokes, 0);
      expect(gmail.revoked, ['tok']);
    });

    test('without a screen it never revokes another mailbox', () async {
      await container.read(gmailLinkProvider).link();
      gmail.profile = 'other@example.com';
      final revoked = await container
          .read(gmailLinkProvider)
          .unlink(removeEmailOnly: false);
      expect(revoked, isFalse);
      expect(gmail.revoked, isEmpty);
    });

    test('without a screen or a token the revoke is skipped', () async {
      await container.read(gmailLinkProvider).link();
      auth.token = null;
      final revoked = await container
          .read(gmailLinkProvider)
          .unlink(removeEmailOnly: false);
      expect(revoked, isFalse);
      expect(
        gmail.requests.where((u) => u.host == 'oauth2.googleapis.com'),
        isEmpty,
      );
      expect(state(), isA<NotLinked>());
    });

    test('asks Google for the linked address on the Unlink screen', () async {
      await container.read(gmailLinkProvider).link();
      final revoked = await container
          .read(gmailLinkProvider)
          .unlink(removeEmailOnly: false, interactive: true);
      expect(revoked, isTrue);
      expect(auth.revokeFor, 'asha@example.com');
      expect(gmail.revoked, isEmpty);
    });

    test('an unconfirmed revoke still clears local state', () async {
      await container.read(gmailLinkProvider).link();
      auth.revoked = false;
      final revoked = await container
          .read(gmailLinkProvider)
          .unlink(removeEmailOnly: false, interactive: true);
      expect(revoked, isFalse);
      expect(state(), isA<NotLinked>());
      expect(await container.read(gmailStoreProvider).email(), isNull);
    });

    test('does nothing when nothing is linked', () async {
      await container.read(gmailLinkProvider).unlink(removeEmailOnly: true);
      expect(auth.revokes, 0);
    });

    test('cancelling the consent links nothing', () async {
      auth.cancel = true;
      expect(await container.read(gmailLinkProvider).link(), isFalse);
      expect(state(), isA<NotLinked>());
    });

    test('a failed consent throws and changes nothing', () async {
      auth.linkError = StateError('config');
      await expectLater(
        container.read(gmailLinkProvider).link(),
        throwsStateError,
      );
      expect(await container.read(gmailStoreProvider).email(), isNull);
    });
  });
}

class _ThrowingKeys extends MemoryKeyStore {
  @override
  Future<List<int>?> read(String name) => throw StateError('keystore');
}

class _RecordingKeys extends MemoryKeyStore {
  _RecordingKeys(this.onWrite);

  final Future<void> Function(String name) onWrite;

  @override
  Future<void> write(String name, List<int> value) async {
    await onWrite(name);
    await super.write(name, value);
  }
}

class _RecordingHost extends FakeHostApi {
  _RecordingHost(this.onClear);

  final Future<void> Function() onClear;

  @override
  Future<void> clearNotifications() async {
    await onClear();
    await super.clearNotifications();
  }
}

class _NoGmailKeys extends MemoryKeyStore {
  @override
  Future<List<int>?> read(String name) =>
      name == 'gmail_email' ? throw StateError('keystore') : super.read(name);
}
