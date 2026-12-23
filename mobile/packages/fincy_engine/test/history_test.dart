import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:test/test.dart';

import 'package:fincy_engine/src/store/database.dart'
    show smsCatchupHigh, smsCatchupHighAt;

import 'history_archive.dart';
import 'support.dart';

void main() {
  final key = List<int>.generate(32, (i) => i);
  final base = loadFixtures().firstWhere((f) => f['name'] == 'hdfc_upi_sent');
  final otp = loadFixtures().firstWhere((f) => f['name'] == 'otp');

  late FincyEngine engine;

  setUp(() async {
    engine = await FincyEngine.open(
      executor: NativeDatabase.memory(),
      parserBundleJson: bundleJson(),
      merchantsJson: merchantsJson(),
      shopWordsJson: shopWordsJson(),
      fingerprintKey: key,
    );
  });

  tearDown(() => engine.close());

  /// [count] parsed messages with ids 1..count.
  FakeArchive parsedInbox(int count) => FakeArchive([
    for (var i = 1; i <= count; i++)
      (id: i, sms: syntheticParsed(base, i, inboxId: i)),
  ]);

  Future<int> countRows(String table) async {
    final row = await engine.database
        .customSelect('SELECT COUNT(*) AS n FROM $table')
        .getSingle();
    return row.read<int>('n');
  }

  Future<ImportProgress> lastOf(Stream<ImportProgress> s) => s.last;

  test('backfill imports newest first and finishes', () async {
    final archive = parsedInbox(7);
    final seen = <ImportProgress>[];
    await engine.backfill(archive, pageLimit: 3).forEach(seen.add);

    expect(seen.last.done, isTrue);
    expect(seen.where((p) => p.done), hasLength(1));
    expect(seen.last.scanned, 7);
    expect(seen.last.admitted, 7);
    expect(seen.last.parsed, 7);
    expect(seen.first.parsed, 3);
    expect((await engine.watchLedger().first), hasLength(7));
    final state = await engine.importState();
    expect(state.backfillDone, isTrue);
    expect(state.lowestId, 1);
    expect(state.highestId, 7);
  });

  test('backfill resumes from the cursor after an interruption', () async {
    final archive = parsedInbox(9)
      ..onPage = (n) {
        if (n == 3) throw StateError('read failed');
      };
    await expectLater(
      engine.backfill(archive, pageLimit: 3).drain<void>(),
      throwsStateError,
    );
    expect(await countRows('transactions'), 6);
    expect((await engine.importState()).lowestId, 4);
    expect((await engine.importState()).backfillDone, isFalse);

    archive.onPage = null;
    final resumed = await lastOf(engine.backfill(archive, pageLimit: 3));
    expect(resumed.parsed, 3);
    expect(resumed.duplicates, 0);
    expect(await countRows('transactions'), 9);
    expect((await engine.importState()).backfillDone, isTrue);
  });

  test('a failing page rolls back its messages and its cursor', () async {
    // Page 1 (ids 3-4) commits. Page 2 ingests fresh messages, then its
    // contract check throws, so none of them may stay.
    final archive = _ScriptedArchive([
      SmsPage(
        admitted: [for (var i = 3; i <= 4; i++) _msg(base, i)],
        scanned: 2,
        lowestId: 3,
        highestId: 4,
      ),
      SmsPage(
        admitted: [for (var i = 1; i <= 2; i++) _msg(base, i)],
        scanned: 2,
        lowestId: 3,
        highestId: 2,
      ),
    ]);
    await expectLater(
      engine.backfill(archive, pageLimit: 2).drain<void>(),
      throwsStateError,
    );
    expect(await countRows('transactions'), 2);
    expect(await countRows('source_events'), 2);
    expect((await engine.importState()).lowestId, 3);
    expect((await engine.importState()).backfillDone, isFalse);
  });

  test('backfill rejects a page that does not go lower', () async {
    final archive = _ScriptedArchive([
      SmsPage(admitted: [_msg(base, 3)], scanned: 1, lowestId: 3, highestId: 3),
      SmsPage(admitted: [_msg(base, 9)], scanned: 1, lowestId: 3, highestId: 3),
    ]);
    await expectLater(
      engine.backfill(archive, pageLimit: 1).drain<void>(),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          isNot(contains(base['body'] as String)),
        ),
      ),
    );
    expect(await countRows('transactions'), 1);
    expect((await engine.importState()).lowestId, 3);
  });

  test('catchUp rejects a page that does not go higher', () async {
    await engine.backfill(parsedInbox(2), pageLimit: 5).drain<void>();
    final archive = _ScriptedArchive([
      // The overlap probe's page: nothing in it.
      const SmsPage(admitted: [], scanned: 0, lowestId: null, highestId: null),
      SmsPage(admitted: [_msg(base, 9)], scanned: 1, lowestId: 5, highestId: 5),
      SmsPage(admitted: [_msg(base, 8)], scanned: 1, lowestId: 5, highestId: 5),
    ]);
    await expectLater(
      engine.catchUp(archive, pageLimit: 1).drain<void>(),
      throwsStateError,
    );
    // The first page committed; the second rolled back.
    expect(await countRows('transactions'), 3);
    expect((await engine.importState()).highestId, 5);
  });

  test('cursor writes only ever move the right way', () async {
    final db = engine.database;
    await db.setCursorIfLower('c', 10);
    await db.setCursorIfLower('c', 12);
    expect(await db.cursor('c'), 10);
    await db.setCursorIfLower('c', 4);
    expect(await db.cursor('c'), 4);
    await db.setCursorIfHigher('h', 5);
    await db.setCursorIfHigher('h', 3);
    expect(await db.cursor('h'), 5);
    await db.setCursorIfHigher('h', 8);
    expect(await db.cursor('h'), 8);
  });

  test('a second import while one runs fails, then the flag clears', () async {
    final archive = parsedInbox(6);
    final attempts = <Future<void>>[];
    archive.onPage = (n) {
      // Called while the first run is mid-flight.
      if (n == 2) {
        for (final s in [engine.catchUp(archive), engine.backfill(archive)]) {
          attempts.add(
            expectLater(
              s.drain<void>(),
              throwsA(
                isA<StateError>().having(
                  (e) => e.message,
                  'message',
                  'history import already running',
                ),
              ),
            ),
          );
        }
      }
    };
    await engine.backfill(archive, pageLimit: 2).drain<void>();
    await Future.wait(attempts);
    expect(attempts, hasLength(2));
    archive.onPage = null;
    expect((await lastOf(engine.catchUp(archive))).done, isTrue);
  });

  test('the flag clears after an error and after a cancel', () async {
    final archive = parsedInbox(6)
      ..onPage = (n) {
        if (n == 2) throw StateError('read failed');
      };
    await expectLater(
      engine.backfill(archive, pageLimit: 2).drain<void>(),
      throwsStateError,
    );
    archive.onPage = null;
    await engine.backfill(archive, pageLimit: 2).first; // cancels after one
    final last = await lastOf(engine.backfill(archive, pageLimit: 2));
    expect(last.done, isTrue);
  });

  test('catchUp finishes an unfinished backfill, then new messages', () async {
    final archive = parsedInbox(4);
    archive.onPage = (n) {
      // Mail arrives while the backfill is between pages.
      if (n == 2) {
        archive.rows.addAll([
          for (var i = 5; i <= 7; i++)
            (id: i, sms: syntheticParsed(base, i, inboxId: i)),
        ]);
      }
    };
    final seen = <ImportProgress>[];
    await engine.catchUp(archive, pageLimit: 2).forEach(seen.add);

    expect(seen.where((p) => p.done), hasLength(1));
    expect(seen.last.done, isTrue);
    expect(seen.last.parsed, 7);
    expect(await countRows('transactions'), 7);
    final state = await engine.importState();
    expect(state.backfillDone, isTrue);
    expect(state.lowestId, 1);
    expect(state.highestId, 7);
  });

  test('cursor advances past pages with nothing admitted', () async {
    final archive = FakeArchive([
      for (var i = 1; i <= 8; i++)
        (id: i, sms: i == 1 ? syntheticParsed(base, 1, inboxId: 1) : null),
    ]);
    final last = await lastOf(engine.backfill(archive, pageLimit: 3));
    expect(last.done, isTrue);
    expect(last.scanned, 8);
    expect(last.admitted, 1);
    expect((await engine.importState()).lowestId, 1);
    expect((await engine.importState()).highestId, 8);
    expect(await countRows('transactions'), 1);
  });

  test('non-financial, rejected and unknown results never stop it', () async {
    final all = loadFixtures();
    final archive = FakeArchive([
      for (var i = 0; i < all.length; i++)
        (
          id: i + 1,
          sms: smsFromFixture(
            all[i],
            receivedAt: DateTime.utc(2026, 1, 1).add(Duration(hours: i)),
          ),
        ),
    ]);
    final last = await lastOf(engine.backfill(archive, pageLimit: 4));
    expect(last.done, isTrue);
    expect(last.nonFinancial, 38);
    expect(last.rejected, 2);
    expect(last.unknown, 7);
    expect(last.parsed + last.duplicates, 85);
    expect(last.scanned, all.length);
  });

  test('catchUp imports only newer messages', () async {
    final archive = parsedInbox(4);
    await engine.backfill(archive, pageLimit: 3).drain<void>();
    archive.rows.addAll([
      for (var i = 5; i <= 9; i++)
        (id: i, sms: syntheticParsed(base, i, inboxId: i)),
    ]);

    final last = await lastOf(engine.catchUp(archive, pageLimit: 2));
    expect(last.done, isTrue);
    // The 4 stored messages are re-read by the probe and add nothing.
    expect(last.scanned, 5);
    expect(last.admitted, 5);
    expect(last.parsed, 5);
    expect(last.duplicates, 0);
    expect(await countRows('transactions'), 9);
    expect((await engine.importState()).highestId, 9);

    // Nothing new: the probe re-reads known messages and counts none.
    final again = await lastOf(engine.catchUp(archive, pageLimit: 2));
    expect(again.done, isTrue);
    expect(again.scanned, 0);
    expect(again.admitted, 0);
    expect(again.parsed, 0);
    expect(again.duplicates, 0);
    expect(await countRows('transactions'), 9);
    expect((await engine.importState()).highestId, 9);
  });

  group('reused inbox ids', () {
    /// A message with a chosen id and its own date and reference.
    ({int id, IncomingSms sms}) row(int id, int n) =>
        (id: id, sms: syntheticParsed(base, n, inboxId: id));

    test(
      'a message that reuses a deleted newest id is ingested once',
      () async {
        final archive = FakeArchive([row(1, 1), row(2, 2), row(3, 3)]);
        await engine.backfill(archive, pageLimit: 10).drain<void>();
        expect(await countRows('transactions'), 3);

        // The newest message is deleted and the next one takes its id.
        archive.rows.removeWhere((r) => r.id == 3);
        archive.rows.add(row(3, 4));

        final first = await lastOf(engine.catchUp(archive, pageLimit: 10));
        expect(first.parsed, 1);
        expect(await countRows('transactions'), 4);
        expect((await engine.importState()).highestId, 3);

        final second = await lastOf(engine.catchUp(archive, pageLimit: 10));
        expect(second.parsed, 0);
        expect(await countRows('transactions'), 4);
        expect(await countRows('source_events'), 4);
      },
    );

    test('the overlap probe does not duplicate or count stored rows', () async {
      final archive = parsedInbox(120);
      await engine.backfill(archive, pageLimit: 50).drain<void>();
      final last = await lastOf(engine.catchUp(archive, pageLimit: 7));
      expect(last.scanned, 0);
      expect(last.parsed, 0);
      expect(last.duplicates, 0);
      expect(await countRows('source_events'), 120);
      expect((await engine.importState()).highestId, 120);
    });

    test('the probe asks for the overlap window below the cursor', () async {
      final archive = parsedInbox(120);
      await engine.backfill(archive, pageLimit: 50).drain<void>();
      archive.afterCalls.clear();
      await engine.catchUp(archive, pageLimit: 7).drain<void>();
      expect(archive.afterCalls, [
        (120 - catchUpOverlap, catchUpOverlap),
        (120, 7),
      ]);
    });

    test('the probe starts at zero for a small cursor', () async {
      final archive = parsedInbox(3);
      await engine.backfill(archive, pageLimit: 10).drain<void>();
      archive.afterCalls.clear();
      await engine.catchUp(archive, pageLimit: 10).drain<void>();
      expect(archive.afterCalls.first, (0, catchUpOverlap));
    });

    test('there is no probe without a high cursor', () async {
      final archive = FakeArchive([]);
      await engine.catchUp(archive, pageLimit: 10).drain<void>();
      expect(archive.afterCalls, [(0, 10)]);
    });

    test('a new message above the cursor is processed once', () async {
      final archive = parsedInbox(5);
      await engine.backfill(archive, pageLimit: 10).drain<void>();
      archive.rows.add(row(6, 6));
      final last = await lastOf(engine.catchUp(archive, pageLimit: 10));
      // The probe page also holds id 6, which is left to the main pass.
      expect(last.parsed, 1);
      expect(last.scanned, 1);
      expect(last.admitted, 1);
      expect(last.duplicates, 0);
      expect(await countRows('source_events'), 6);
    });

    test('a reused id is ingested and counted once', () async {
      final archive = FakeArchive([row(1, 1), row(2, 2), row(3, 3)]);
      await engine.backfill(archive, pageLimit: 10).drain<void>();
      archive.rows.removeWhere((r) => r.id == 3);
      archive.rows.add(row(3, 4));
      final last = await lastOf(engine.catchUp(archive, pageLimit: 10));
      expect(last.parsed, 1);
      expect(last.admitted, 1);
      expect(last.scanned, 1);
      expect(last.duplicates, 0);
    });

    Future<Map<String, int>> stats() async {
      final rows = await engine.database
          .customSelect('SELECT kind, count FROM ingest_stats')
          .get();
      return {
        for (final r in rows) r.read<String>('kind'): r.read<int>('count'),
      };
    }

    test(
      'catch-ups with only old messages change no counts or stats',
      () async {
        final archive = FakeArchive([
          row(1, 1),
          (id: 2, sms: _otp(otp, 2)),
          row(3, 3),
          (id: 4, sms: _otp(otp, 4)),
        ]);
        await engine.backfill(archive, pageLimit: 10).drain<void>();
        final before = await stats();
        expect(before, isNotEmpty);
        for (var i = 0; i < 2; i++) {
          final last = await lastOf(engine.catchUp(archive, pageLimit: 10));
          expect(last.scanned, 0);
          expect(last.admitted, 0);
          expect(last.parsed, 0);
          expect(last.duplicates, 0);
          expect(last.nonFinancial, 0);
          expect(await stats(), before);
        }
      },
    );

    test('a reused id with a non-financial message changes no stats', () async {
      final archive = FakeArchive([row(1, 1), row(2, 2)]);
      await engine.backfill(archive, pageLimit: 10).drain<void>();
      archive.rows
        ..removeWhere((r) => r.id == 2)
        ..add((id: 2, sms: _otp(otp, 9, inboxId: 2)));
      final last = await lastOf(engine.catchUp(archive, pageLimit: 10));
      expect(last.nonFinancial, 0);
      expect(last.scanned, 0);
      expect(await stats(), isEmpty);
    });

    test('new messages beyond a small page limit are all read', () async {
      final archive = parsedInbox(5);
      await engine.backfill(archive, pageLimit: 10).drain<void>();
      archive.rows.addAll([row(6, 6), row(7, 7), row(8, 8), row(9, 9)]);
      final last = await lastOf(engine.catchUp(archive, pageLimit: 2));
      expect(last.parsed, 4);
      expect(await countRows('transactions'), 9);
    });

    test('the same id and date is still a duplicate', () async {
      final archive = FakeArchive([row(1, 1), row(2, 2)]);
      await engine.backfill(archive, pageLimit: 10).drain<void>();
      final result = await engine.ingest([archive.rows.last.sms!]);
      expect(result.duplicates, 1);
      expect(await countRows('source_events'), 2);
    });

    test('the cursor never moves down', () async {
      final archive = parsedInbox(10);
      await engine.backfill(archive, pageLimit: 10).drain<void>();
      archive.rows.removeWhere((r) => r.id > 7);
      await engine.catchUp(archive, pageLimit: 10).drain<void>();
      expect((await engine.importState()).highestId, 10);
    });
  });

  // Android answers an empty cursor while a just-granted READ_SMS has not
  // reached the SMS provider yet. That must not end the backfill for good.
  test('an empty first page does not mark the backfill done', () async {
    final archive = FakeArchive([]);
    final first = await lastOf(engine.backfill(archive, pageLimit: 3));
    expect(first.done, isTrue);
    expect(first.scanned, 0);
    expect((await engine.importState()).backfillDone, isFalse);

    archive.rows.addAll(parsedInbox(4).rows);
    final second = await lastOf(engine.backfill(archive, pageLimit: 3));
    expect(second.parsed, 4);
    final state = await engine.importState();
    expect(state.backfillDone, isTrue);
    expect(state.lowestId, 1);
    expect(state.highestId, 4);
  });

  test('catchUp before backfill runs backfill', () async {
    final archive = parsedInbox(5);
    final last = await lastOf(engine.catchUp(archive, pageLimit: 2));
    expect(last.done, isTrue);
    expect(last.parsed, 5);
    expect((await engine.importState()).backfillDone, isTrue);
  });

  test('overlapping pages do not duplicate', () async {
    final archive = parsedInbox(6)..overlap = true;
    final first = await lastOf(engine.backfill(archive, pageLimit: 3));
    expect(first.parsed, 6);
    expect(first.duplicates, 1);
    expect(await countRows('transactions'), 6);

    // Reinstall-like: cursors lost, same inbox read again.
    await engine.database.customStatement('DELETE FROM cursors');
    final again = await lastOf(engine.backfill(parsedInbox(6), pageLimit: 3));
    expect(again.parsed, 0);
    expect(again.duplicates, 6);
    expect(await countRows('transactions'), 6);
    expect(await countRows('source_events'), 6);
  });

  test('a zero-admitted first page seeds the high-water mark', () async {
    final archive = FakeArchive([
      (id: 1, sms: smsFromFixture(otp, receivedAt: DateTime.utc(2026))),
      (id: 2, sms: null),
    ]);
    await engine.backfill(archive, pageLimit: 1).drain<void>();
    final state = await engine.importState();
    expect(state.highestId, 2);
    expect(state.lowestId, 1);
  });

  group('no-change catch-up (#134)', () {
    Future<void> tablesQuiet() =>
        Future<void>.delayed(const Duration(milliseconds: 100));

    test('an unchanged inbox top reads no page and writes nothing', () async {
      final archive = _TopArchive(parsedInbox(3));
      await engine.catchUp(archive).drain<void>();
      final reads = archive.inner.afterCalls.length;
      final runs = engine.classifyRuns;
      var writes = 0;
      final sub = engine.database.tableUpdates().listen((_) => writes++);

      final last = await lastOf(engine.catchUp(archive));
      await tablesQuiet();
      await sub.cancel();

      expect(last.done, isTrue);
      expect(last.scanned, 0);
      expect(archive.inner.afterCalls.length, reads);
      expect(writes, 0);
      expect(engine.classifyRuns, runs);
    });

    test('a reused id with a different date runs the full catch-up', () async {
      final archive = _TopArchive(parsedInbox(3));
      await engine.catchUp(archive).drain<void>();
      final reads = archive.inner.afterCalls.length;
      archive.topOverride = SmsTop(
        id: 3,
        receivedAtMillis: archive.top0.receivedAtMillis + 1000,
      );

      await engine.catchUp(archive).drain<void>();

      expect(archive.inner.afterCalls.length, greaterThan(reads));
    });

    test('a new top runs the catch-up and stores the new top time', () async {
      final archive = _TopArchive(parsedInbox(3));
      await engine.catchUp(archive).drain<void>();
      archive.inner.rows.add((
        id: 4,
        sms: syntheticParsed(base, 4, inboxId: 4),
      ));

      final last = await lastOf(engine.catchUp(archive));

      expect(last.parsed, 1);
      final at = await engine.database.cursor(smsCatchupHighAt);
      expect(at, archive.top0.receivedAtMillis);
      expect(archive.top0.id, 4);
    });

    test('an archive without SmsInboxTop behaves as before', () async {
      final archive = parsedInbox(2);
      await engine.catchUp(archive).drain<void>();
      final reads = archive.afterCalls.length;
      await engine.catchUp(archive).drain<void>();
      expect(archive.afterCalls.length, greaterThan(reads));
      expect(await engine.database.cursor(smsCatchupHighAt), isNull);
    });

    test('a top() that throws falls back to the normal catch-up', () async {
      final archive = _TopArchive(parsedInbox(2))..failTop = true;
      final last = await lastOf(engine.catchUp(archive));
      expect(last.parsed, 2);
      expect(await engine.database.cursor(smsCatchupHighAt), isNull);
    });

    test('an empty inbox top stores nothing', () async {
      final archive = _TopArchive(FakeArchive([]));
      await engine.catchUp(archive).drain<void>();
      expect(await engine.database.cursor(smsCatchupHighAt), isNull);
    });

    test('an unfinished backfill is not skipped by a matching top', () async {
      final archive = _TopArchive(parsedInbox(6));
      await engine.backfill(archive.inner, pageLimit: 2).take(1).drain<void>();
      await engine.database.setCursor(
        smsCatchupHighAt,
        archive.top0.receivedAtMillis,
      );
      await engine.database.setCursor(smsCatchupHigh, 6);

      await engine.catchUp(archive, pageLimit: 2).drain<void>();

      expect((await engine.importState()).backfillDone, isTrue);
    });
  });

  group('rescan after a bundle update', () {
    late Directory dir;
    late File file;
    final v1Json = File('test/fixtures/bundle_v1.json').readAsStringSync();

    setUp(() async {
      await engine.close();
      dir = Directory.systemTemp.createTempSync('fincy_rescan');
      file = File('${dir.path}/ledger.db');
    });

    tearDown(() => dir.deleteSync(recursive: true));

    Future<FincyEngine> openOn(String bundle) => FincyEngine.open(
      executor: NativeDatabase(file),
      parserBundleJson: bundle,
      merchantsJson: merchantsJson(),
      shopWordsJson: shopWordsJson(),
      fingerprintKey: key,
    );

    /// Inbox ids 1..n, one per fixture name: the first is read by the old
    /// bundle, the rupee-sign one is `unknown` to it, the Canara and slice
    /// ones are not even bank messages to it, and the OTP never is.
    FakeArchive inbox() {
      const names = [
        'hdfc_upi_sent',
        'hdfc_upi_sent_rupee_sign',
        'canara_upi_paid',
        'slice_card_txn',
        'otp',
      ];
      final fixtures = loadFixtures();
      return FakeArchive([
        for (var i = 0; i < names.length; i++)
          (
            id: i + 1,
            sms: IncomingSms(
              sender:
                  fixtures.firstWhere((f) => f['name'] == names[i])['sender']!
                      as String,
              body: RawText(
                (fixtures.firstWhere((f) => f['name'] == names[i])['body']!
                        as String) +
                    // The generic reader refuses "upcoming"; a template does
                    // not, so only the current bundle reads the rupee sign.
                    (i == 1 ? '\nUpcoming offers on UPI' : ''),
              ),
              receivedAt: DateTime.utc(2026, 3, 1).add(Duration(hours: i)),
              inboxId: i + 1,
            ),
          ),
      ]);
    }

    Future<List<Object?>> column(
      FincyEngine e,
      String sql,
      String name,
    ) async => [
      for (final r in await e.database.customSelect(sql).get()) r.data[name],
    ];

    Future<List<Object?>> txnIds(FincyEngine e) =>
        column(e, 'SELECT id FROM transactions ORDER BY id', 'id');

    Future<List<Object?>> stats(FincyEngine e) => column(
      e,
      "SELECT kind || '=' || count AS s FROM ingest_stats ORDER BY kind",
      's',
    );

    /// A v1 engine that finished the backfill, then closed.
    Future<({List<Object?> ids, List<Object?> stats, ImportState state})>
    backfillWithV1() async {
      final old = await openOn(v1Json);
      await old.backfill(inbox()).drain<void>();
      final before = (
        ids: await txnIds(old),
        stats: await stats(old),
        state: await old.importState(),
      );
      await old.close();
      return before;
    }

    test(
      'rescan adds messages the old bundle missed and keeps existing ids',
      () async {
        final before = await backfillWithV1();
        expect(before.ids, hasLength(1));

        engine = await openOn(bundleJson());
        expect(await engine.needsRescan(), isTrue);
        final last = await engine.rescan(inbox()).last;

        expect(last.done, isTrue);
        expect(last.scanned, 5);
        // The rupee-sign skeleton is upgraded (it repeats the first payment's
        // reference, so it links to that transaction); Canara and slice add
        // two new ones.
        expect(last.parsed, 3);
        expect(last.duplicates, 1);
        expect(last.nonFinancial, 1);
        final ids = await txnIds(engine);
        expect(ids, hasLength(3));
        expect(ids.first, before.ids.single);
        expect(await engine.needsRescan(), isFalse);
        expect(await engine.importState(), before.state);
        // The upgraded skeleton is still one event, now parsed.
        expect(
          await column(
            engine,
            'SELECT outcome FROM source_events ORDER BY id',
            'outcome',
          ),
          ['parsed', 'parsed', 'parsed', 'parsed'],
        );
        // Every transaction is classified.
        expect(await engine.database.hasUnclassified(), isFalse);
      },
    );

    test('rescan turns an unknown skeleton into a parsed payment', () async {
      for (final skeleton in ['unknown', 'rejected']) {
        dir.deleteSync(recursive: true);
        dir.createSync();
        await backfillWithV1();
        final old = await openOn(v1Json);
        await old.database.customStatement(
          "UPDATE source_events SET outcome = '$skeleton' "
          "WHERE template_id IS NULL",
        );
        await old.close();

        final e = await openOn(bundleJson());
        await e.rescan(inbox()).drain<void>();
        final upgraded = await e.database
            .customSelect(
              "SELECT outcome, template_id, amount_paise, bundle_version, "
              "reason FROM source_events WHERE inbox_id = 2",
            )
            .getSingle();
        expect(upgraded.read<String>('outcome'), 'parsed');
        expect(upgraded.read<String?>('template_id'), isNotNull);
        expect(upgraded.read<int?>('amount_paise'), isNotNull);
        expect(upgraded.read<int>('bundle_version'), 12);
        expect(upgraded.read<String?>('reason'), isNull);
        final linked = await column(
          e,
          'SELECT COUNT(*) AS n FROM txn_events te JOIN source_events s '
              'ON s.id = te.event_id WHERE s.inbox_id = 2',
          'n',
        );
        expect(linked, [1]);
        await e.close();
      }
    });

    test('a rescan fills the balance of messages already stored', () async {
      final fixture = loadFixtures().firstWhere(
        (f) => f['name'] == 'hdfc_upi_sent',
      );
      final archive = FakeArchive([
        (
          id: 1,
          sms: IncomingSms(
            sender: fixture['sender']! as String,
            body: RawText('${fixture['body']}\nAvl Bal Rs 9,520.00'),
            receivedAt: DateTime.utc(2026, 12, 5, 11),
            inboxId: 1,
          ),
        ),
      ]);
      final old = await openOn(v1Json);
      await old.backfill(archive).drain<void>();
      await old.database.customStatement(
        'UPDATE source_events SET balance_paise = NULL',
      );
      await old.close();

      engine = await openOn(bundleJson());
      await engine.rescan(archive).drain<void>();
      expect(
        await column(
          engine,
          'SELECT balance_paise FROM source_events',
          'balance_paise',
        ),
        [952000],
      );
    });

    test('one reference months apart is two payments', () async {
      // A bill's customer number read as the reference repeats every month.
      IncomingSms bill(int id, DateTime at) => IncomingSms(
        sender: 'VM-KOTAKB',
        body: RawText(
          'Rs 499.00 debited from A/c XX1234 to SAMPLE FIBRE. '
          'Ref No 100200300',
        ),
        receivedAt: at,
        inboxId: id,
      );
      engine = await openOn(bundleJson());
      await engine
          .backfill(
            FakeArchive([
              for (final (id, at) in [
                (1, DateTime.utc(2026, 10, 4, 10)),
                (2, DateTime.utc(2026, 11, 4, 10)),
                // The same payment, sent again an hour later.
                (3, DateTime.utc(2026, 11, 4, 11)),
              ])
                (id: id, sms: bill(id, at)),
            ]),
          )
          .drain<void>();
      expect(await txnIds(engine), hasLength(2));
    });

    group('a bank that was not listed before', () {
      // An older bundle: no South Indian Bank, so its sender is unlisted.
      String before() {
        final json = jsonDecode(bundleJson()) as Map<String, Object?>;
        return jsonEncode({
          ...json,
          'version': 8,
          'banks': [
            for (final b in json['banks']! as List<Object?>)
              if ((b! as Map<String, Object?>)['id'] != 'sib') b,
          ],
        });
      }

      IncomingSms paid({String sender = 'VM-SIBSMS', int? inboxId = 1}) =>
          IncomingSms(
            sender: sender,
            body: RawText(
              'Rs 310.00 debited from A/c XX4411 to VPA kirana@ybl. '
              'UPI Ref 700000000031',
            ),
            receivedAt: DateTime.utc(2026, 12, 2, 10),
            inboxId: inboxId,
          );

      Future<FakeArchive> readBefore({String? change}) async {
        final archive = FakeArchive([(id: 1, sms: paid())]);
        final old = await openOn(before());
        await old.backfill(archive).drain<void>();
        if (change != null) await old.database.customStatement(change);
        await old.close();
        return archive;
      }

      Future<List<Object?>> rows(String name) =>
          column(engine, 'SELECT $name FROM transactions', name);

      test('a rescan counts it once, under the bank name', () async {
        final archive = await readBefore();
        engine = await openOn(bundleJson());
        await engine.rescan(archive).drain<void>();
        expect(await rows('bank'), ['South Indian Bank']);
        expect(await rows('ledger_class'), ['spend']);
        expect(await column(engine, 'SELECT bank FROM source_events', 'bank'), [
          'South Indian Bank',
        ]);
      });

      for (final (name, sender, account) in [
        ('another bank', 'VM-HDFCBK', '7788'),
        ('another account of the bank', 'VM-SIBSMS', '7788'),
      ]) {
        test('a payment of $name does not hold it', () async {
          final other = IncomingSms(
            sender: sender,
            body: RawText(
              'Rs 310.00 debited from A/c XX$account to VPA other@ybl.',
            ),
            receivedAt: DateTime.utc(2026, 12, 2, 11),
            inboxId: 2,
          );
          final archive = FakeArchive([
            (id: 1, sms: paid()),
            (id: 2, sms: other),
          ]);
          final old = await openOn(before());
          await old.backfill(archive).drain<void>();
          await old.close();
          engine = await openOn(bundleJson());
          await engine.rescan(archive).drain<void>();
          expect(
            await column(
              engine,
              "SELECT ledger_class FROM transactions WHERE account_last4 = "
                  "'4411'",
              'ledger_class',
            ),
            ['spend'],
          );
        });
      }

      test('a rescan gives an unsure row its direction', () async {
        final archive = await readBefore(
          change:
              "UPDATE transactions SET direction = 'unknown', "
              "ledger_class = 'needsReview'",
        );
        engine = await openOn(bundleJson());
        await engine.rescan(archive).drain<void>();
        expect(await rows('direction'), ['debit']);
        expect(await rows('ledger_class'), ['spend']);
      });

      test('a row the user answered about is left as it is', () async {
        final archive = await readBefore();
        final old = await openOn(before());
        await old.setExcluded(
          (await txnIds(old)).single! as int,
          excluded: true,
        );
        await old.close();
        engine = await openOn(bundleJson());
        await engine.rescan(archive).drain<void>();
        expect(await rows('bank'), ['SIBSMS']);
        expect(await txnIds(engine), hasLength(1));
      });

      test(
        'it stays in review beside another payment of that amount',
        () async {
          final archive = await readBefore();
          final old = await openOn(before());
          await old.database.customStatement(
            'INSERT INTO transactions (amount_paise, direction, ledger_class, '
            'occurred_at, bank, method) SELECT amount_paise, direction, '
            "'spend', occurred_at, 'Email', method FROM transactions",
          );
          await old.close();
          engine = await openOn(bundleJson());
          await engine.rescan(archive).drain<void>();
          expect(
            await column(
              engine,
              "SELECT ledger_class FROM transactions WHERE bank <> 'Email'",
              'ledger_class',
            ),
            ['needsReview'],
          );
        },
      );

      test('a statement row of that payment keeps it in review', () async {
        final archive = await readBefore();
        final old = await openOn(before());
        // The day before: further from the SMS than two SMS twins may be.
        final day = DateTime.utc(2026, 12, 1);
        await old.importStatement(
          StatementReading(
            bankId: 'sib',
            accountLast4: '4411',
            from: day,
            to: day,
            unreadable: 0,
            rows: [
              StatementRow(
                day: day,
                amount: const Paise(31000),
                direction: Direction.debit,
                balance: const Paise(100000),
                payee: null,
                reference: null,
                positionInDay: 0,
              ),
            ],
          ),
          bank: 'South Indian Bank',
          accountLast4: '4411',
        );
        await old.close();
        engine = await openOn(bundleJson());
        await engine.rescan(archive).drain<void>();
        expect((await engine.monthSummary(2026, 12)).spend, const Paise(31000));
      });

      for (final (name, alert, spend) in [
        ('a debit card alert', 'Debit Card XX4411 used: Rs 310.00 debited', 0),
        ('an account alert', 'Rs 310.00 debited from A/c XX4411', 31000),
      ]) {
        test('$name beside a statement of another ending', () async {
          final archive = FakeArchive([
            (
              id: 1,
              sms: IncomingSms(
                sender: 'VM-SIBSMS',
                body: RawText('$alert to VPA kirana@ybl. UPI Ref 700000000032'),
                receivedAt: DateTime.utc(2026, 12, 2, 10),
                inboxId: 1,
              ),
            ),
          ]);
          final old = await openOn(before());
          await old.backfill(archive).drain<void>();
          final day = DateTime.utc(2026, 12, 1);
          await old.importStatement(
            StatementReading(
              bankId: 'sib',
              accountLast4: '9922',
              from: day,
              to: day,
              unreadable: 0,
              rows: [
                StatementRow(
                  day: day,
                  amount: const Paise(31000),
                  direction: Direction.debit,
                  balance: const Paise(100000),
                  payee: null,
                  reference: null,
                  positionInDay: 0,
                ),
              ],
            ),
            bank: 'South Indian Bank',
            accountLast4: '9922',
          );
          await old.close();
          engine = await openOn(bundleJson());
          await engine.rescan(archive).drain<void>();
          // The statement row always counts; the alert's row when not held.
          expect(
            (await engine.monthSummary(2026, 12)).spend,
            Paise(31000 + spend),
          );
        });
      }

      test('a twin with another reference is not a twin', () async {
        String paidTo(String ref) =>
            'Rs 20.00 debited from A/c XX4411 to VPA metro@ybl. UPI Ref $ref';
        final archive = FakeArchive([
          for (var i = 1; i <= 2; i++)
            (
              id: i,
              sms: IncomingSms(
                sender: 'VM-SIBSMS',
                body: RawText(paidTo('70000000004$i')),
                receivedAt: DateTime.utc(2026, 12, 2, 10 + 2 * i),
                inboxId: i,
              ),
            ),
        ]);
        final old = await openOn(before());
        await old.backfill(archive).drain<void>();
        await old.close();
        engine = await openOn(bundleJson());
        await engine.rescan(archive).drain<void>();
        expect(await rows('ledger_class'), ['spend', 'spend']);
      });

      test('the same message delivered again is not a second event', () async {
        // Hyphenless: the raw code keeps its category letter, the listed one
        // does not, and there is no inbox id to match on.
        final sms = paid(sender: 'VMSIBSMSS', inboxId: null);
        final old = await openOn(before());
        await old.ingest([sms]);
        await old.close();
        engine = await openOn(bundleJson());
        await engine.ingest([sms]);
        expect(await txnIds(engine), hasLength(1));
        expect(
          await column(engine, 'SELECT id FROM source_events', 'id'),
          hasLength(1),
        );
      });
    });

    test('a counted cash withdrawal stays counted after a rescan', () async {
      final archive = FakeArchive([
        (
          id: 1,
          sms: IncomingSms(
            sender: 'VM-HDFCBK',
            body: RawText(
              'Withdrawn Rs.1700 From HDFC Bank Card x4411 At LAKE ROAD ATM On '
              '2026-12-03:18:21:09',
            ),
            receivedAt: DateTime.utc(2026, 12, 3, 13),
            inboxId: 1,
          ),
        ),
      ]);
      final json = jsonDecode(bundleJson()) as Map<String, Object?>;
      final old = await openOn(jsonEncode({...json, 'version': 8}));
      await old.backfill(archive).drain<void>();
      // As an older app stored it: the machine's place as the payee.
      for (final sql in [
        "UPDATE source_events SET counterparty = 'LAKE ROAD ATM', "
            "template_id = 'generic.debit_card'",
        "UPDATE transactions SET counterparty = 'LAKE ROAD ATM', "
            "ledger_class = 'spend'",
      ]) {
        await old.database.customStatement(sql);
      }
      await old.close();
      engine = await openOn(bundleJson());
      await engine.rescan(archive).drain<void>();
      expect((await engine.monthSummary(2026, 12)).spend, const Paise(170000));
    });

    test('a held cash withdrawal counts after a rescan, once', () async {
      final archive = FakeArchive([
        for (final (i, body) in [
          'Rs.1700 withdrawn from A/c XX4411 at KOTAK ATM on 03-12-26.',
          'Withdrawn Rs.900 From HDFC Bank Card x9922 At LAKE ROAD ATM On '
              '2026-12-03:18:21:09',
        ].indexed)
          (
            id: i + 1,
            sms: IncomingSms(
              sender: i == 0 ? 'VM-KOTAKB' : 'VM-HDFCBK',
              body: RawText(body),
              receivedAt: DateTime.utc(2026, 12, 3, 13 + i),
              inboxId: i + 1,
            ),
          ),
      ]);
      final old = await openOn(bundleJson());
      await old.backfill(archive).drain<void>();
      // As the version before stored them: no cash stamp, held for review.
      for (final sql in [
        "UPDATE source_events SET template_id = 'generic' "
            "WHERE template_id = 'generic.cash'",
        "UPDATE source_events SET template_id = 'generic.debit_card' "
            "WHERE template_id = 'generic.cash_debit_card'",
        "UPDATE transactions SET ledger_class = 'needsReview'",
      ]) {
        await old.database.customStatement(sql);
      }
      await old.close();
      engine = await openOn(bundleJson());
      await engine.rescan(archive).drain<void>();
      expect((await engine.monthSummary(2026, 12)).spend, const Paise(260000));
      Future<Object> dump() async => [
        for (final t in ['transactions', 'source_events'])
          (await engine.database.customSelect('SELECT * FROM $t').get()).map(
            (r) => '${r.data}',
          ),
      ].toString();
      final once = await dump();
      await engine.rescan(archive).drain<void>();
      expect(await dump(), once);
    });

    group('a counted row a newer bundle reads otherwise', () {
      // An older bundle: one that lacks what [change] takes out of the
      // classifier.
      String before(void Function(Map<String, Object?> classifier) change) {
        final json = jsonDecode(bundleJson()) as Map<String, Object?>;
        change(json['classifier']! as Map<String, Object?>);
        return jsonEncode({...json, 'version': 8});
      }

      Future<FakeArchive> readBefore(String old, String body) async {
        final archive = FakeArchive([
          (
            id: 1,
            sms: IncomingSms(
              sender: 'VM-KOTAKB',
              body: RawText(body),
              receivedAt: DateTime.utc(2026, 12, 2, 10),
              inboxId: 1,
            ),
          ),
        ]);
        final app = await openOn(old);
        await app.backfill(archive).drain<void>();
        expect(
          await column(
            app,
            'SELECT ledger_class FROM transactions',
            'ledger_class',
          ),
          ['spend'],
        );
        await app.close();
        return archive;
      }

      Future<List<Object?>> rows(String name) =>
          column(engine, 'SELECT $name FROM transactions', name);

      /// A rescan, then the one of the next bundle.
      Future<void> rescanTwice(FakeArchive archive) async {
        for (final version in [12, 13]) {
          final json = jsonDecode(bundleJson()) as Map<String, Object?>;
          engine = await openOn(jsonEncode({...json, 'version': version}));
          await engine.rescan(archive).drain<void>();
          if (version == 12) await engine.close();
        }
      }

      test('as no payment: held in review, never deleted', () async {
        final old = before(
          (c) => (c['notCompleted']! as List<Object?>).remove(
            r'\brequested money\b',
          ),
        );
        final archive = await readBefore(
          old,
          'SAMPLE SHOP requested money Rs 99.00 from your a/c XX4411, '
          'debited on approval. Ref 700000000050',
        );
        await rescanTwice(archive);
        expect(await rows('ledger_class'), ['needsReview']);
        expect((await engine.monthSummary(2026, 12)).spend, const Paise(0));
      });

      test('the other way round: held in review, not flipped', () async {
        final old = before((c) {
          c['creditWords'] = [r'\bnothing\b'];
          c['debitWords'] = [r'\bsent\b'];
        });
        final archive = await readBefore(
          old,
          'Rs 300.00 sent to your SBI A/c XX4411. UPI Ref 700000000051',
        );
        await rescanTwice(archive);
        expect(await rows('direction'), ['debit']);
        expect(await rows('ledger_class'), ['needsReview']);
        final summary = await engine.monthSummary(2026, 12);
        expect(summary.spend, const Paise(0));
        expect(summary.income, const Paise(0));
      });
    });

    group('repair of what an older bundle misread', () {
      // An older bundle: the shipped one with a lower version.
      final oldBundle = jsonEncode({
        ...(jsonDecode(bundleJson()) as Map<String, Object?>),
        'version': 7,
      });

      ({int id, IncomingSms? sms}) entry(int id, DateTime at, String body) => (
        id: id,
        sms: IncomingSms(
          sender: 'VM-KOTAKB',
          body: RawText(body),
          receivedAt: at,
          inboxId: id,
        ),
      );
      String netflix(String ref) =>
          'Rs 199.00 debited from A/c XX1234 to VPA netflix@ybl. '
          'UPI Reference number $ref';
      final september = DateTime.utc(2026, 9, 4, 10);
      final december = DateTime.utc(2026, 12, 4, 10);

      /// The stored rows as an older app stored them: one ledger row, joined on the
      /// word "number". Returns that row's id.
      Future<int> joinOnFakeReference(FincyEngine old) async {
        final db = old.database;
        final ids = (await txnIds(old)).cast<int>();
        for (final sql in [
          "UPDATE source_events SET reference = 'number'",
          "UPDATE transactions SET reference = 'number'",
          'DELETE FROM txn_events',
          'INSERT INTO txn_events (txn_id, event_id) '
              'SELECT ${ids.first}, id FROM source_events',
          'DELETE FROM transactions WHERE id <> ${ids.first}',
          'DELETE FROM txn_classification WHERE txn_id <> ${ids.first}',
        ]) {
          await db.customStatement(sql);
        }
        return ids.first;
      }

      /// With [live] the messages were read as they came, oldest first.
      Future<FakeArchive> mergedLedger([
        List<({int id, IncomingSms? sms})>? rows,
        bool live = false,
      ]) async {
        final archive = FakeArchive(
          rows ??
              [
                entry(1, september, netflix('634511111111')),
                entry(2, december, netflix('634522222222')),
              ],
        );
        final old = await openOn(oldBundle);
        if (live) {
          await old.backfill(FakeArchive([archive.rows.first])).drain<void>();
          await old.catchUp(archive).drain<void>();
        } else {
          await old.backfill(archive).drain<void>();
        }
        await joinOnFakeReference(old);
        await old.close();
        return archive;
      }

      Future<List<Object?>> classes() => column(
        engine,
        'SELECT ledger_class FROM transactions ORDER BY occurred_at',
        'ledger_class',
      );

      // The two messages of one payment, an hour apart.
      List<({int id, IncomingSms? sms})> sentTwice() => [
        entry(1, december, netflix('634511111111')),
        entry(
          2,
          december.add(const Duration(hours: 1)),
          '${netflix('634511111111')}.',
        ),
      ];

      test('one payment sent twice stays one', () async {
        final archive = await mergedLedger(sentTwice());
        engine = await openOn(bundleJson());
        await engine.rescan(archive).drain<void>();
        expect(await txnIds(engine), hasLength(1));
        expect(await classes(), ['spend']);
      });

      for (final live in [false, true]) {
        test('one payment sent twice keeps the answer the user gave '
            '(live: $live)', () async {
          final archive = await mergedLedger(sentTwice(), live);
          engine = await openOn(bundleJson());
          final kept = (await txnIds(engine)).single! as int;
          await engine.confirmLooksRight(kept);
          await engine.rescan(archive).drain<void>();
          expect(await txnIds(engine), [kept]);
          expect(
            await column(engine, 'SELECT event_id FROM txn_events', 'event_id'),
            hasLength(2),
          );
        });
      }

      test('a payment whose alert was handled keeps its id and mark', () async {
        final archive = FakeArchive([
          entry(1, december, netflix('634511111111')),
        ]);
        final old = await openOn(oldBundle);
        await old.backfill(archive).drain<void>();
        final id = (await txnIds(old)).single! as int;
        for (final table in ['source_events', 'transactions']) {
          await old.database.customStatement(
            'UPDATE $table SET reference = NULL',
          );
        }
        await old.markHandled(id, HandledHow.yes);
        await old.close();

        engine = await openOn(bundleJson());
        await engine.rescan(archive).drain<void>();
        expect(await txnIds(engine), [id]);
        expect(
          await column(engine, 'SELECT txn_id FROM payment_prompts', 'txn_id'),
          [id],
        );
        expect(
          await column(
            engine,
            'SELECT reference FROM transactions',
            'reference',
          ),
          ['634511111111'],
        );
      });

      test('payments with no payee count once split', () async {
        String bare(String ref) =>
            'Rs 199.00 debited from A/c XX1234. UPI Reference number $ref';
        final archive = await mergedLedger([
          entry(1, september, bare('634511111111')),
          entry(2, december, bare('634522222222')),
        ]);
        engine = await openOn(bundleJson());
        await engine.rescan(archive).drain<void>();
        expect(await classes(), ['spend', 'spend']);
      });

      test('an email and an SMS joined on a word are split, each on its own '
          'day', () async {
        final old = await openOn(oldBundle);
        await old.ingestEmails([
          IncomingEmail(
            from: 'alerts@hdfcbank.net',
            subject: RawText('Transaction alert'),
            body: RawText(
              'Rs 199.00 debited from A/c XX1234 to HOTSTAR. '
              'UPI Reference number 634511111111',
            ),
            receivedAt: september,
            messageId: 'm1',
          ),
        ]);
        final archive = FakeArchive([
          entry(
            1,
            december,
            'Rs 199.00 debited from A/c XX1234 to PRIME. '
            'UPI Reference number 634522222222',
          ),
        ]);
        await old.backfill(archive).drain<void>();
        expect(await txnIds(old), hasLength(2));
        final kept = await joinOnFakeReference(old);
        // The SMS wrote its own facts over the email's.
        await old.database.customStatement(
          'UPDATE transactions SET '
          'occurred_at = (SELECT occurred_at FROM source_events '
          "WHERE channel = 'sms'), counterparty = 'PRIME' WHERE id = $kept",
        );
        await old.close();

        engine = await openOn(bundleJson());
        await engine.rescan(archive).drain<void>();
        final rows = await engine.watchLedger().first;
        expect(
          {for (final r in rows) r.occurredAt.toUtc()},
          {september, december},
        );
        expect(
          {for (final r in rows) r.id == kept: r.counterparty},
          {true: 'HOTSTAR', false: 'PRIME'},
        );
      });

      test('payments merged on a word are split, with their real '
          'references', () async {
        final archive = await mergedLedger();
        engine = await openOn(bundleJson());
        await engine.rescan(archive).drain<void>();

        final ids = await txnIds(engine);
        expect(ids, hasLength(2));
        expect(
          await column(
            engine,
            'SELECT reference FROM transactions ORDER BY reference',
            'reference',
          ),
          ['634511111111', '634522222222'],
        );
        expect(
          await column(
            engine,
            'SELECT COUNT(*) AS n FROM txn_events GROUP BY txn_id',
            'n',
          ),
          [1, 1],
        );
        // The split-off payment keeps what its message said.
        expect(
          await column(engine, 'SELECT upi_id FROM transactions', 'upi_id'),
          ['netflix@ybl', 'netflix@ybl'],
        );
        // A second run finds nothing to repair.
        await engine.rescan(archive).drain<void>();
        expect(await txnIds(engine), ids);
      });

      test('an email-only install is repaired without the messages', () async {
        await mergedLedger();
        engine = await openOn(bundleJson());
        await engine.markEmailRescanned();
        expect(await txnIds(engine), hasLength(2));
        expect(await engine.database.hasUnclassified(), isFalse);
      });

      final limitAlert = entry(
        1,
        december,
        'Your Kotak Credit Card XX0000 has been used for a transaction of '
        'USD 23.60 at SAMPLE SHOP. The Available Credit Limit on your card is '
        'INR 1,19,324.52.',
      );

      /// The alert as an older app stored it: a spend of the credit limit.
      Future<void> misreadLimit() async {
        final old = await openOn(oldBundle);
        await old
            .backfill(
              FakeArchive([
                entry(
                  1,
                  december,
                  'Rs 1,19,324.52 debited from card XX0000 at SAMPLE SHOP',
                ),
              ]),
            )
            .drain<void>();
        await old.close();
      }

      test('a payment the message never made is removed', () async {
        await misreadLimit();
        engine = await openOn(bundleJson());
        expect(await txnIds(engine), hasLength(1));
        await engine.rescan(FakeArchive([limitAlert])).drain<void>();
        expect(await txnIds(engine), isEmpty);
      });

      test('a payment read with the wrong amount gets the right one', () async {
        await misreadLimit();
        engine = await openOn(bundleJson());
        await engine
            .rescan(
              FakeArchive([
                entry(
                  1,
                  december,
                  'Rs 1,980.50 debited from card XX0000 at SAMPLE SHOP',
                ),
              ]),
            )
            .drain<void>();
        expect(
          await column(
            engine,
            'SELECT amount_paise FROM transactions',
            'amount_paise',
          ),
          [198050],
        );
      });

      test('one the user has answered about stays', () async {
        await misreadLimit();
        engine = await openOn(bundleJson());
        final id = (await txnIds(engine)).single! as int;
        await engine.confirmLooksRight(id);
        await engine.rescan(FakeArchive([limitAlert])).drain<void>();
        expect(await txnIds(engine), [id]);
      });

      group('generic emails an older bundle read are read again', () {
        IncomingEmail mail(
          String body, {
          String id = 'm1',
          String from = 'alerts@hdfcbank.net',
          DateTime? at,
        }) => IncomingEmail(
          messageId: id,
          from: from,
          subject: RawText('Transaction alert'),
          body: RawText(body),
          receivedAt: at ?? december,
        );

        const misread = 'Rs 1,19,324.52 debited from A/c XX0000 to SAMPLE SHOP';
        const right = 'Rs 1,980.50 debited from A/c XX0000 to SAMPLE SHOP';

        /// An older app stored [mails]; the current one then opens the ledger.
        Future<void> storedByOldApp(List<IncomingEmail> mails) async {
          final old = await openOn(oldBundle);
          await old.ingestEmails(mails);
          expect(await old.staleEmailIds(), isEmpty);
          await old.close();
          engine = await openOn(bundleJson());
        }

        Future<List<Object?>> amounts() => column(
          engine,
          'SELECT amount_paise FROM transactions ORDER BY amount_paise',
          'amount_paise',
        );

        test('a wrong amount is corrected, once', () async {
          await storedByOldApp([mail(misread)]);
          expect(await engine.staleEmailIds(), ['m1']);
          await engine.rereadEmails({'m1': mail(right)});
          await engine.classifyIfDirty();
          expect(await amounts(), [198050]);
          expect(await engine.staleEmailIds(), isEmpty);
          expect(await engine.knownEmailIds(['m1']), {'m1'});
        });

        test('a payment the email never made is removed', () async {
          await storedByOldApp([mail(misread)]);
          const alert =
              'Your Kotak Credit Card XX0000 has been used for a transaction of '
              'USD 23.60 at SAMPLE SHOP. The Available Credit Limit on your card '
              'is INR 1,19,324.52.';
          await engine.rereadEmails({'m1': mail(alert)});
          expect(await amounts(), isEmpty);
          expect(await engine.staleEmailIds(), isEmpty);
          expect(await engine.knownEmailIds(['m1']), {'m1'});
        });

        test('a mail that is gone keeps its payment and is not asked for '
            'again', () async {
          await storedByOldApp([mail(misread)]);
          await engine.rereadEmails({'m1': null});
          expect(await amounts(), [11932452]);
          expect(await engine.staleEmailIds(), isEmpty);
        });

        test('a sender the user removed takes nothing back', () async {
          const from = 'alerts@mybank.example';
          final old = await openOn(oldBundle);
          await old.addEmailSender(from);
          await old.ingestEmails([mail(misread, from: from)]);
          await old.removeEmailSender(from);
          await old.close();
          engine = await openOn(bundleJson());
          await engine.rereadEmails({'m1': mail(misread, from: from)});
          expect(await amounts(), [11932452]);
          expect(await engine.staleEmailIds(), isEmpty);
        });

        test('a payment the user answered about stays', () async {
          await storedByOldApp([mail(misread)]);
          final id = (await txnIds(engine)).single! as int;
          await engine.confirmLooksRight(id);
          await engine.rereadEmails({'m1': mail(right)});
          expect(await txnIds(engine), [id]);
          expect(await engine.staleEmailIds(), isEmpty);
        });

        test('an email and an SMS of one payment, hours apart, join on the '
            'real reference', () async {
          const text =
              'Rs 199.00 debited from A/c XX1234 to HOTSTAR. '
              'UPI Reference number 634511111111';
          final late = december.add(const Duration(hours: 10));
          final old = await openOn(oldBundle);
          await old.ingestEmails([mail(text, at: late)]);
          // As the repair of the fake reference left it.
          for (final table in ['source_events', 'transactions']) {
            await old.database.customStatement(
              'UPDATE $table SET reference = NULL',
            );
          }
          await old
              .backfill(FakeArchive([entry(1, december, text)]))
              .drain<void>();
          await old.close();
          engine = await openOn(bundleJson());
          expect(await txnIds(engine), hasLength(2));

          await engine.rereadEmails({'m1': mail(text, at: late)});
          expect(await txnIds(engine), hasLength(1));
        });
      });
    });

    test('rescan does not count non-financial messages again', () async {
      final before = await backfillWithV1();
      engine = await openOn(bundleJson());
      await engine.rescan(inbox()).drain<void>();
      expect(await stats(engine), before.stats);
    });

    test(
      'a dropped NEFT credit SMS is read by the rescan and joins the email row',
      () async {
        final at = DateTime.utc(2026, 12, 2, 10);
        final archive = FakeArchive([
          (
            id: 1,
            sms: IncomingSms(
              sender: 'AD-HDFCBK-S',
              body: RawText(
                'Update! INR 93,089.00 deposited in HDFC Bank A/c XX1234 on '
                '02-DEC-26 for NEFT Cr-ICIC0099999-ACME TECH SOLUTIONS PVT '
                'LTD-Ravi Kumar-INXXXXXXXXXX0353.Avl bal INR 93,160.80. '
                'Cheque deposits in A/C are subject to clearing',
              ),
              receivedAt: at,
              inboxId: 1,
            ),
          ),
        ]);
        // The old bundle drops it, and so leaves no payment behind.
        final old = await openOn(v1Json);
        await old.backfill(archive).drain<void>();
        expect(await txnIds(old), isEmpty);
        await old.close();

        // The Gmail alert arrives first: a row with the email channel only.
        engine = await openOn(bundleJson());
        await engine.ingestEmails([
          emailOf(
            body:
                'Dear Customer, Amount of INR 93,089.00 has been credited to '
                'A/c XX1234 at MUMBAI on account of NEFT on 02-DEC-2026.',
            at: at.add(const Duration(minutes: 5)),
          ),
        ]);
        expect(await engine.watchLedger().first, hasLength(1));

        expect(await engine.needsRescan(), isTrue);
        await engine.rescan(archive).drain<void>();

        final entry = (await engine.watchLedger().first).single;
        expect(entry.channels, {Channel.sms, Channel.email});
        expect(entry.amount.value, 9308900);
        expect(entry.counterparty, 'ACME TECH SOLUTIONS PVT LTD');
      },
    );

    test('rescan keeps user decisions', () async {
      await backfillWithV1();
      var e = await openOn(v1Json);
      final id = (await e.watchLedger().first).single.id;
      await e.setCategory(id, 'shopping');
      await e.confirmLooksRight(id);
      await e.close();

      e = await openOn(bundleJson());
      await e.rescan(inbox()).drain<void>();
      final entries = await e.watchLedger().first;
      expect(entries, hasLength(3));
      final kept = entries.firstWhere((x) => x.id == id);
      expect(kept.category, 'shopping');
      expect(kept.categorySource, CategorySource.userTxn);
      expect(kept.looksRightConfirmed, isTrue);
      await e.close();
    });

    test('an empty answer leaves the rescan pending', () async {
      await backfillWithV1();
      engine = await openOn(bundleJson());
      await engine.rescan(FakeArchive([])).drain<void>();
      expect(await engine.needsRescan(), isTrue);
    });

    test('a rescan page that does not move down fails', () async {
      await backfillWithV1();
      engine = await openOn(bundleJson());
      final archive = _StuckArchive(inbox());
      await expectLater(
        engine.rescan(archive, pageLimit: 2).drain<void>(),
        throwsStateError,
      );
      expect(await engine.needsRescan(), isTrue);
    });

    test(
      'only a finished backfill under this bundle marks it scanned',
      () async {
        engine = await openOn(bundleJson());
        expect(await engine.needsRescan(), isFalse); // nothing imported yet
        await engine.backfill(inbox()).drain<void>();
        expect(await engine.needsRescan(), isFalse);
        await engine.close();

        // An old install: backfill done under v1, then only catch-up under v2.
        dir.deleteSync(recursive: true);
        dir.createSync();
        await backfillWithV1();
        engine = await openOn(bundleJson());
        await engine.catchUp(inbox()).drain<void>();
        expect(await engine.needsRescan(), isTrue);
        await engine.rescan(inbox()).drain<void>();
        expect(await engine.needsRescan(), isFalse);
      },
    );

    test(
      'a backfill begun under v1 and finished under v2 still owes a rescan',
      () async {
        var e = await openOn(v1Json);
        await e.backfill(inbox(), pageLimit: 2).first; // then cancelled
        await e.close();

        e = await openOn(bundleJson());
        await e.backfill(inbox(), pageLimit: 2).drain<void>();
        expect((await e.importState()).backfillDone, isTrue);
        expect(await e.needsRescan(), isTrue);
        await e.rescan(inbox()).drain<void>();
        expect(await e.needsRescan(), isFalse);
        await e.close();
      },
    );

    test('backfill over a finished install leaves a pending rescan', () async {
      await backfillWithV1();
      engine = await openOn(bundleJson());
      await engine.backfill(inbox()).drain<void>();
      expect(await engine.needsRescan(), isTrue);
    });

    test('an empty first page records no bundle version', () async {
      engine = await openOn(bundleJson());
      await engine.backfill(FakeArchive([])).drain<void>();
      await engine.backfill(inbox()).drain<void>();
      expect(await engine.needsRescan(), isFalse);
    });

    test('a fresh catch-up marks the bundle as scanned', () async {
      engine = await openOn(bundleJson());
      await engine.catchUp(inbox()).drain<void>();
      expect(await engine.needsRescan(), isFalse);
    });

    test(
      'a pattern saved without payment ids is refreshed after reopen',
      () async {
        engine = await openOn(bundleJson());
        await engine.catchUp(inbox()).drain<void>();
        // Rows from before #130 kept no payment ids; one the detectors no
        // longer find (turned off) must not stay without them.
        await engine.database.customStatement(
          "INSERT INTO pattern_candidates (id, kind, status, evidence, facts_json, "
          "updated_at) VALUES ('old', 'rides', 'off', 3, '{\"count\":3}', 0)",
        );
        expect(await engine.database.hasPatternsWithoutIds(), isTrue);
        await engine.close();

        engine = await openOn(bundleJson());
        await engine.monthSummary(2026, 3);
        // The first read classifies once: every pattern now carries its ids.
        expect(await engine.database.hasPatternsWithoutIds(), isFalse);
      },
    );

    test('rows of a cancelled backfill are classified after reopen', () async {
      engine = await openOn(bundleJson());
      await engine.backfill(inbox(), pageLimit: 2).first; // then cancelled
      // The cancel classifies; wipe that as if the classify had failed.
      expect(await engine.database.hasUnclassified(), isFalse);
      await engine.database.customStatement('DELETE FROM txn_classification');
      await engine.close();

      engine = await openOn(bundleJson());
      // Opening runs no query; the first month summary classifies.
      expect(await engine.database.hasUnclassified(), isTrue);
      await engine.monthSummary(2026, 3);
      expect(await engine.database.hasUnclassified(), isFalse);
      expect(await engine.watchLedger().first, isNotEmpty);
    });
  });
}

IncomingSms _msg(Map<String, Object?> fixture, int n) =>
    syntheticParsed(fixture, n, inboxId: n);

/// Serves the given pages in order, whatever the cursor says.
final class _ScriptedArchive implements SmsArchive {
  _ScriptedArchive(this.pages);
  final List<SmsPage> pages;
  int _next = 0;

  SmsPage _take() => _next < pages.length
      ? pages[_next++]
      : const SmsPage(
          admitted: [],
          scanned: 0,
          lowestId: null,
          highestId: null,
        );

  @override
  Future<SmsPage> pageBefore(int? beforeId, int limit) async => _take();

  @override
  Future<SmsPage> pageAfter(int afterId, int limit) async => _take();
}

/// A non-financial message with an inbox id and its own date.
IncomingSms _otp(Map<String, Object?> fixture, int n, {int? inboxId}) =>
    IncomingSms(
      sender: fixture['sender'] as String,
      body: RawText(fixture['body'] as String),
      receivedAt: DateTime.utc(2026, 2, 1).add(Duration(minutes: n)),
      inboxId: inboxId ?? n,
    );

/// An inbox that also reports its newest row, like the Android reader.
final class _TopArchive implements SmsArchive, SmsInboxTop {
  _TopArchive(this.inner);

  final FakeArchive inner;
  SmsTop? topOverride;
  bool failTop = false;

  SmsTop get top0 {
    final newest = inner.rows.reduce((a, b) => a.id > b.id ? a : b);
    return SmsTop(
      id: newest.id,
      receivedAtMillis: newest.sms!.receivedAt.millisecondsSinceEpoch,
    );
  }

  @override
  Future<SmsTop?> top() async {
    if (failTop) throw StateError('top failed');
    if (topOverride != null) return topOverride;
    return inner.rows.isEmpty ? null : top0;
  }

  @override
  Future<SmsPage> pageBefore(int? beforeId, int limit) =>
      inner.pageBefore(beforeId, limit);

  @override
  Future<SmsPage> pageAfter(int afterId, int limit) =>
      inner.pageAfter(afterId, limit);
}

/// Answers every `pageBefore` with the newest page, whatever the cursor.
final class _StuckArchive implements SmsArchive {
  const _StuckArchive(this.inner);

  final SmsArchive inner;

  @override
  Future<SmsPage> pageBefore(int? beforeId, int limit) =>
      inner.pageBefore(null, limit);

  @override
  Future<SmsPage> pageAfter(int afterId, int limit) =>
      inner.pageAfter(afterId, limit);
}
