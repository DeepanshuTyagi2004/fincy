import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:test/test.dart';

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
    final rows = [
      for (var i = 1; i <= 4; i++)
        (id: i, sms: syntheticParsed(base, i, inboxId: i)),
    ];
    // The page's messages ingest, then its cursor write throws.
    await expectLater(
      engine.backfill(_NullIdArchive(rows), pageLimit: 2).drain<void>(),
      throwsA(isA<TypeError>()),
    );
    expect(await countRows('transactions'), 0);
    expect(await countRows('source_events'), 0);
    expect((await engine.importState()).lowestId, isNull);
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
    expect(last.nonFinancial, 7);
    expect(last.rejected, 2);
    expect(last.unknown, 1);
    expect(last.parsed + last.duplicates, 9);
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
    expect(last.scanned, 5);
    expect(last.parsed, 5);
    expect(await countRows('transactions'), 9);
    expect((await engine.importState()).highestId, 9);

    final again = await lastOf(engine.catchUp(archive, pageLimit: 2));
    expect(again.scanned, 0);
    expect(again.done, isTrue);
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

  test(
    'a page of only non-financial rows needs no cursor seed twice',
    () async {
      final archive = FakeArchive([
        (id: 1, sms: smsFromFixture(otp, receivedAt: DateTime.utc(2026))),
        (id: 2, sms: null),
      ]);
      await engine.backfill(archive, pageLimit: 1).drain<void>();
      expect((await engine.importState()).highestId, 2);
    },
  );
}

/// Serves rows whose page has no highest id, which makes the cursor write
/// throw after the page's messages were ingested.
final class _NullIdArchive implements SmsArchive {
  _NullIdArchive(this.rows);
  final List<({int id, IncomingSms? sms})> rows;

  @override
  Future<SmsPage> pageBefore(int? beforeId, int limit) async => SmsPage(
    admitted: [for (final r in rows) r.sms!],
    scanned: rows.length,
    lowestId: 1,
    highestId: null,
  );

  @override
  Future<SmsPage> pageAfter(int afterId, int limit) => pageBefore(null, limit);
}
