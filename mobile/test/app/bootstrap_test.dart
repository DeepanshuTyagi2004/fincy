import 'dart:convert';
import 'dart:io';

import 'package:fincy/app/bootstrap.dart';
import 'package:fincy/app/key_store.dart';
import 'package:fincy/app/providers.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/common.dart';

import '../support/fake_host_api.dart';
import '../support/memory_key_store.dart';

class _NoCipherDb implements CommonDatabase {
  @override
  ResultSet select(String sql, [List<Object?> parameters = const []]) =>
      ResultSet(const [], null, const []);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ThrowingDb implements CommonDatabase {
  @override
  void execute(String sql, [List<Object?> parameters = const []]) =>
      throw StateError('bad $sql');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Reads throw, as a decrypt error from the plugin would; writes go through.
class _ReadFailsKeyStore implements KeyStore {
  _ReadFailsKeyStore(this._inner);

  final MemoryKeyStore _inner;
  int reads = 0;

  @override
  Future<List<int>?> read(String name) {
    reads++;
    throw StateError('decrypt failed key=abcd');
  }

  @override
  Future<void> write(String name, List<int> value) => _inner.write(name, value);
}

List<Map<String, Object?>> _fixtures() =>
    (jsonDecode(
              File(
                'packages/fincy_engine/test/fixtures/sms.json',
              ).readAsStringSync(),
            )
            as List<Object?>)
        .cast<Map<String, Object?>>();

IncomingSms _sms(String name, {DateTime? receivedAt}) {
  final f = _fixtures().firstWhere((f) => f['name'] == name);
  return IncomingSms(
    sender: f['sender']! as String,
    body: RawText(f['body']! as String),
    receivedAt: receivedAt ?? DateTime.parse(f['receivedAt']! as String),
  );
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final bundleJson = File('assets/parser/bundle.json').readAsStringSync();
  late Directory dir;
  late MemoryKeyStore keys;
  late FakeHostApi host;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('bootstrap');
    keys = MemoryKeyStore();
    host = FakeHostApi();
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<AppStart> start() =>
      bootstrap(keys: keys, dataDir: dir, bundleJson: bundleJson, host: host);

  test('database file is encrypted on disk', () async {
    final first = await start();
    expect(first.startedFresh, isFalse);
    await first.engine.ingest([_sms('hdfc_upi_sent')]);
    await first.engine.close();

    final header = File('${dir.path}/fincy.db').openSync()..setPositionSync(0);
    final bytes = header.readSync(16);
    header.closeSync();
    expect(
      utf8.decode(bytes, allowMalformed: true),
      isNot('SQLite format 3\u0000'),
    );
    expect(keys.values['ledger_db_key'], hasLength(32));
    expect(keys.values['fingerprint_key'], hasLength(32));
  });

  test('reopens with the stored key', () async {
    final first = await start();
    await first.engine.ingest([_sms('hdfc_upi_sent')]);
    await first.engine.close();

    final second = await start();
    addTearDown(second.engine.close);
    expect(second.startedFresh, isFalse);
    expect(await second.engine.watchLedger().first, hasLength(1));
  });

  test('lost key starts a fresh database', () async {
    final first = await start();
    await first.engine.ingest([_sms('hdfc_upi_sent')]);
    await first.engine.close();

    keys.values.remove('ledger_db_key');
    final second = await start();
    addTearDown(second.engine.close);
    expect(second.startedFresh, isTrue);
    expect(await second.engine.watchLedger().first, isEmpty);
    final names = dir.listSync().map((e) => e.uri.pathSegments.last).toList();
    expect(
      names.where((n) => n.startsWith('fincy.db.unreadable-')),
      hasLength(1),
    );
    expect(names, contains('fincy.db'));
  });

  test('recovery moves side files too and keeps only the newest set', () async {
    final first = await start();
    await first.engine.close();
    for (final stale in ['', '-wal']) {
      File('${dir.path}/fincy.db.unreadable-1$stale').writeAsStringSync('x');
    }
    for (final side in ['-journal', '-wal', '-shm']) {
      File('${dir.path}/fincy.db$side').writeAsStringSync('');
    }
    File('${dir.path}/notes.txt').writeAsStringSync('keep');

    keys.values.remove('ledger_db_key');
    final second = await start();
    addTearDown(second.engine.close);

    final names = dir.listSync().map((e) => e.uri.pathSegments.last).toList();
    final stamp = RegExp(r'unreadable-(\d+)$')
        .firstMatch(
          names.firstWhere((n) => RegExp(r'unreadable-\d+$').hasMatch(n)),
        )!
        .group(1);
    expect(stamp, isNot('1'));
    expect(
      names.where((n) => n.contains('unreadable')),
      unorderedEquals([
        'fincy.db.unreadable-$stamp',
        'fincy.db.unreadable-$stamp-journal',
        'fincy.db.unreadable-$stamp-wal',
        'fincy.db.unreadable-$stamp-shm',
      ]),
    );
    expect(names, contains('notes.txt'));
  });

  test('a wrong key is treated like a lost key', () async {
    final first = await start();
    await first.engine.close();
    keys.values['ledger_db_key'] = List<int>.filled(32, 7);
    final second = await start();
    addTearDown(second.engine.close);
    expect(second.startedFresh, isTrue);
  });

  test('other open failures are rethrown, not treated as a lost key', () async {
    // A directory where the database file should be: SQLITE_CANTOPEN.
    Directory('${dir.path}/fincy.db').createSync();
    await expectLater(start(), throwsA(anything));
  });

  test('a failing close still renames the unreadable file', () async {
    final first = await start();
    await first.engine.ingest([_sms('hdfc_upi_sent')]);
    await first.engine.close();
    keys.values.remove('ledger_db_key');
    final second = await bootstrap(
      keys: keys,
      dataDir: dir,
      bundleJson: bundleJson,
      host: host,
      closeEngine: (e) async {
        await e.close();
        throw StateError('close failed');
      },
    );
    addTearDown(second.engine.close);
    expect(second.startedFresh, isTrue);
    final names = dir.listSync().map((e) => e.uri.pathSegments.last);
    expect(
      names.where((n) => n.startsWith('fincy.db.unreadable-')),
      hasLength(1),
    );
  });

  test('the ledger and its side files are excluded from backup', () async {
    final first = await start();
    addTearDown(first.engine.close);
    final db = '${dir.path}/fincy.db';
    expect(host.excluded.first, db);
    expect(
      host.excluded,
      everyElement(anyOf(db, '$db-wal', '$db-shm', '$db-journal')),
    );
    for (final path in host.excluded) {
      expect(File(path).existsSync(), isTrue, reason: 'only existing files');
    }
  });

  test('a fresh start after a lost key is excluded from backup too', () async {
    final first = await start();
    await first.engine.ingest([_sms('hdfc_upi_sent')]);
    await first.engine.close();
    keys.values.remove('ledger_db_key');
    host.excluded.clear();
    final second = await start();
    addTearDown(second.engine.close);
    expect(second.startedFresh, isTrue);
    expect(host.excluded, contains('${dir.path}/fincy.db'));
    expect(host.excluded.any((p) => p.contains('unreadable')), isFalse);
  });

  test('a failing backup exclusion does not block the launch', () async {
    host.excludeFails = true;
    final first = await start();
    addTearDown(first.engine.close);
    expect(first.startedFresh, isFalse);
    expect(host.excluded, isNotEmpty);
  });

  test('an unreadable key store entry counts as a lost key', () async {
    final first = await start();
    await first.engine.ingest([_sms('hdfc_upi_sent')]);
    await first.engine.close();
    final broken = _ReadFailsKeyStore(keys);
    final second = await bootstrap(
      keys: broken,
      dataDir: dir,
      bundleJson: bundleJson,
      host: host,
    );
    addTearDown(second.engine.close);
    expect(second.startedFresh, isTrue);
    expect(broken.reads, greaterThan(0));
    // The fresh keys were written; the failure text never surfaced.
    expect(keys.values['ledger_db_key'], hasLength(32));
  });

  test('PRAGMA key failure hides the statement and key', () {
    expect(
      () => applyKey(_ThrowingDb(), List<int>.filled(32, 0xab)),
      throwsA(
        isA<StateError>().having(
          (e) => e.toString(),
          'text',
          allOf(
            contains('PRAGMA key failed'),
            isNot(contains('abab')),
            isNot(contains('PRAGMA key =')),
            isNot(contains('bad')),
          ),
        ),
      ),
    );
  });

  test('a corrupt stored key reads as absent', () {
    expect(decodeStoredKey(null), isNull);
    expect(decodeStoredKey('not base64!!'), isNull);
    expect(decodeStoredKey(base64Encode([1, 2, 3])), [1, 2, 3]);
  });

  test('cipher check fails loudly without sqlite3mc', () {
    expect(() => checkCipher(_NoCipherDb()), throwsStateError);
  });

  test('engineProvider must be overridden, nowProvider defaults to now', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(() => container.read(engineProvider), throwsA(anything));
    final skew = container.read(nowProvider).difference(DateTime.now().toUtc());
    expect(skew.abs(), lessThan(const Duration(seconds: 5)));
  });

  group('providers', () {
    late AppStart app;
    late ProviderContainer container;

    // Mon 2026-12-07 00:30 IST is Sun 2026-12-06 19:00 UTC.
    final now = DateTime.utc(2026, 12, 9, 6);

    setUp(() async {
      app = await start();
      container = ProviderContainer(
        overrides: [
          engineProvider.overrideWithValue(app.engine),
          nowProvider.overrideWithValue(now),
        ],
      );
    });
    tearDown(() async {
      container.dispose();
      await app.engine.close();
    });

    test("weekSpendProvider sums only this IST week's debits", () async {
      await app.engine.ingest([
        // Sunday 2026-12-06 23:59 IST: previous week.
        _sms('hdfc_upi_sent', receivedAt: DateTime.utc(2026, 12, 6, 18, 29)),
        // Monday 2026-12-07 00:00 IST: first day of this week.
        _sms('sbi_upi_debit', receivedAt: DateTime.utc(2026, 12, 6, 18, 30)),
        // Wednesday 2026-12-09 IST.
        _sms('icici_upi_debit', receivedAt: DateTime.utc(2026, 12, 9, 4)),
        // Credit: ignored.
        _sms('hdfc_upi_credit', receivedAt: DateTime.utc(2026, 12, 8, 4)),
        // Next Monday 00:00 IST: next week.
        _sms(
          'sbi_upi_debit_upper',
          receivedAt: DateTime.utc(2026, 12, 13, 18, 30),
        ),
        // Body date wins over receipt time: Saturday 2026-12-05 IST.
        _sms('axis_upi_debit'),
      ]);
      container.listen(ledgerProvider, (_, _) {});
      await container.read(ledgerProvider.future);
      final week = container.read(weekSpendProvider);
      expect(week.todayIndex, 2);
      expect(week.perDay.map((p) => p.value), [12000, 0, 149900, 0, 0, 0, 0]);
    });

    test('weekSpendProvider is empty before the ledger loads', () {
      final week = container.read(weekSpendProvider);
      expect(week.perDay, everyElement(const Paise(0)));
      expect(week.perDay, hasLength(7));
    });

    test('recentDebitsProvider returns the three newest debits', () async {
      await app.engine.ingest([
        _sms('hdfc_upi_sent', receivedAt: DateTime.utc(2026, 12, 6)),
        _sms('sbi_upi_debit', receivedAt: DateTime.utc(2026, 12, 7)),
        _sms('icici_upi_debit', receivedAt: DateTime.utc(2026, 12, 8)),
        _sms('hdfc_upi_credit', receivedAt: DateTime.utc(2026, 12, 9)),
        _sms('axis_upi_debit'),
      ]);
      container.listen(ledgerProvider, (_, _) {});
      await container.read(ledgerProvider.future);
      final recent = container.read(recentDebitsProvider);
      expect(recent.map((e) => e.amount.value), [149900, 12000, 25000]);
    });

    test('monthSummaryProvider reads the engine for the month', () async {
      await app.engine.ingest([_sms('hdfc_upi_sent')]);
      container.listen(ledgerProvider, (_, _) {});
      await container.read(ledgerProvider.future);
      final summary = await container.read(
        monthSummaryProvider((year: 2026, month: 12)).future,
      );
      expect(summary.spend, const Paise(25000));
      final current = await container.read(currentMonthSummaryProvider.future);
      expect(current.spend, const Paise(25000));
    });
  });
}
