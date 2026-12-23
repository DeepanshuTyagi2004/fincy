import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fincy/app/bootstrap.dart';
import 'package:fincy/app/key_store.dart';
import 'package:fincy/app/providers.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../support/entries.dart';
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

/// Reads throw, as a decrypt error from the plugin would, for the first
/// [failures] calls (all of them by default); writes are recorded.
class _ReadFailsKeyStore implements KeyStore {
  _ReadFailsKeyStore(this._inner, {this.failures = 1 << 30});

  final MemoryKeyStore _inner;
  final int failures;
  int reads = 0;
  final writes = <String>[];

  @override
  Future<List<int>?> read(String name) {
    if (reads++ < failures) throw StateError('decrypt failed key=abcd');
    return _inner.read(name);
  }

  @override
  Future<void> write(String name, List<int> value) {
    writes.add(name);
    return _inner.write(name, value);
  }
}

/// Never read: proves a start over leaves the old keys alone.
class _NoReadKeyStore extends MemoryKeyStore {
  @override
  Future<List<int>?> read(String name) => throw StateError('read $name');
}

/// The second write throws, once: a start over cut off between its two keys.
class _SecondWriteFails extends MemoryKeyStore {
  int _writes = 0;

  @override
  Future<void> write(String name, List<int> value) {
    if (++_writes == 2) throw StateError('write failed');
    return super.write(name, value);
  }
}

Map<String, List<int>> _snapshot(Directory dir) => {
  for (final f in dir.listSync().whereType<File>())
    f.uri.pathSegments.last: f.readAsBytesSync(),
};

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
  final merchantsJson = File('assets/parser/merchants.json').readAsStringSync();
  final shopWordsJson = File(
    'assets/parser/shop_words.json',
  ).readAsStringSync();
  late Directory dir;
  late MemoryKeyStore keys;
  late FakeHostApi host;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('bootstrap');
    keys = MemoryKeyStore();
    host = FakeHostApi();
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<AppStart> start() => bootstrap(
    keys: keys,
    dataDir: dir,
    bundleJson: bundleJson,
    merchantsJson: merchantsJson,
    shopWordsJson: shopWordsJson,
    host: host,
  );

  test('bootstrap sets WAL and busy timeout', () async {
    final started = await start();
    addTearDown(started.engine.close);
    final db = started.engine.database;
    final mode = await db.customSelect('PRAGMA journal_mode').getSingle();
    final timeout = await db.customSelect('PRAGMA busy_timeout').getSingle();
    expect(mode.data.values.single, 'wal');
    expect(timeout.data.values.single, 5000);
  });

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

  group('allowFreshStart: false (popup, background read)', () {
    Future<AppStart> secondary() => bootstrap(
      keys: keys,
      dataDir: dir,
      bundleJson: bundleJson,
      merchantsJson: merchantsJson,
      shopWordsJson: shopWordsJson,
      host: host,
      allowFreshStart: false,
    );

    /// Keys, file names and the database bytes: all must stay as they were.
    Map<String, Object?> snapshot() => {
      'keys': {
        for (final e in keys.values.entries) e.key: [...e.value],
      },
      'files': dir.listSync().map((e) => e.uri.pathSegments.last).toList()
        ..sort(),
      'db': File('${dir.path}/fincy.db').readAsBytesSync(),
    };

    Future<void> seeded() async {
      final first = await start();
      await first.engine.ingest([_sms('hdfc_upi_sent')]);
      await first.engine.close();
    }

    for (final name in ['ledger_db_key', 'fingerprint_key']) {
      test('a missing $name throws and writes nothing', () async {
        await seeded();
        keys.values.remove(name);
        final before = snapshot();
        await expectLater(secondary(), throwsA(isA<FreshStartRefused>()));
        expect(snapshot(), before);
      });
    }

    test('a wrong key throws and leaves the database where it was', () async {
      await seeded();
      keys.values['ledger_db_key'] = List<int>.filled(32, 7);
      final before = snapshot();
      await expectLater(secondary(), throwsA(isA<FreshStartRefused>()));
      expect(snapshot(), before);
    });

    test('no database file throws and creates none', () async {
      await seeded();
      File('${dir.path}/fincy.db').deleteSync();
      for (final f in dir.listSync()) {
        f.deleteSync();
      }
      await expectLater(secondary(), throwsA(isA<FreshStartRefused>()));
      expect(dir.listSync(), isEmpty);
    });

    test('with the keys and the file it opens the ledger', () async {
      await seeded();
      final second = await secondary();
      addTearDown(second.engine.close);
      expect(second.startedFresh, isFalse);
      expect(await second.engine.watchLedger().first, hasLength(1));
    });

    test('the refusal text carries nothing', () {
      expect(
        const FreshStartRefused().toString(),
        'FreshStartRefused: only the app may start a new ledger',
      );
    });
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
      merchantsJson: merchantsJson,
      shopWordsJson: shopWordsJson,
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

  Future<AppStart> startWith(
    KeyStore store, {
    bool startOver = false,
    List<Duration>? waits,
  }) => bootstrap(
    keys: store,
    dataDir: dir,
    bundleJson: bundleJson,
    merchantsJson: merchantsJson,
    shopWordsJson: shopWordsJson,
    host: host,
    startOver: startOver,
    wait: (d) async => waits?.add(d),
  );

  Future<void> seedLedger() async {
    final first = await start();
    await first.engine.ingest([_sms('hdfc_upi_sent')]);
    await first.engine.close();
  }

  test(
    'a read that throws once is retried and the stored key is used',
    () async {
      await seedLedger();
      final stored = {
        for (final e in keys.values.entries) e.key: List<int>.of(e.value),
      };
      final flaky = _ReadFailsKeyStore(keys, failures: 1);
      final waits = <Duration>[];
      final second = await startWith(flaky, waits: waits);
      addTearDown(second.engine.close);
      expect(second.startedFresh, isFalse);
      expect(flaky.writes, isEmpty);
      expect(keys.values, stored);
      expect(waits, [const Duration(milliseconds: 200)]);
      expect(await second.engine.watchLedger().first, hasLength(1));
    },
  );

  test(
    'three failed reads throw KeyStoreUnavailable and touch nothing',
    () async {
      await seedLedger();
      for (final side in ['-journal', '-wal', '-shm']) {
        File('${dir.path}/fincy.db$side').writeAsStringSync('side$side');
      }
      final before = _snapshot(dir);
      final broken = _ReadFailsKeyStore(keys);
      final waits = <Duration>[];
      await expectLater(
        startWith(broken, waits: waits),
        throwsA(isA<KeyStoreUnavailable>()),
      );
      expect(broken.reads, 3);
      expect(broken.writes, isEmpty);
      expect(waits, [
        const Duration(milliseconds: 200),
        const Duration(milliseconds: 400),
      ]);
      final after = _snapshot(dir);
      expect(after.keys, unorderedEquals(before.keys));
      for (final name in before.keys) {
        expect(after[name], before[name], reason: name);
      }
    },
  );

  test('KeyStoreUnavailable text carries no cause or key', () {
    final text = const KeyStoreUnavailable().toString();
    expect(text, isNot(contains('abcd')));
    expect(text, isNot(contains('decrypt')));
    expect(text, contains('KeyStoreUnavailable'));
  });

  test('the default wait really waits', () async {
    // Default `wait` is Future.delayed; one real 200 ms retry covers it.
    await seedLedger();
    final flaky = _ReadFailsKeyStore(keys, failures: 1);
    final second = await bootstrap(
      keys: flaky,
      dataDir: dir,
      bundleJson: bundleJson,
      merchantsJson: merchantsJson,
      shopWordsJson: shopWordsJson,
      host: host,
    );
    addTearDown(second.engine.close);
    expect(second.startedFresh, isFalse);
  });

  for (final (label, value) in [
    ('16 bytes', List<int>.filled(16, 1)),
    ('33 bytes', List<int>.filled(33, 1)),
  ]) {
    test('a stored key of $label counts as a lost key', () async {
      await seedLedger();
      keys.values['ledger_db_key'] = value;
      final second = await start();
      addTearDown(second.engine.close);
      expect(second.startedFresh, isTrue);
      expect(keys.values['ledger_db_key'], hasLength(32));
    });
  }

  test(
    'a start over cut off between the key writes does not get stuck',
    () async {
      await seedLedger();
      final store = _SecondWriteFails()..values.addAll(keys.values);
      await expectLater(
        startWith(store, startOver: true),
        throwsA(isA<StateError>()),
      );
      // The database was not touched; only the first key changed.
      expect(File('${dir.path}/fincy.db').existsSync(), isTrue);
      final next = await startWith(store);
      addTearDown(next.engine.close);
      expect(next.startedFresh, isTrue);
      final names = dir.listSync().map((e) => e.uri.pathSegments.last);
      expect(
        names.where((n) => n.startsWith('fincy.db.unreadable-')),
        hasLength(1),
      );
    },
  );

  test('start over replaces both keys without reading them', () async {
    await seedLedger();
    final oldDb = List<int>.of(keys.values['ledger_db_key']!);
    final oldFingerprint = List<int>.of(keys.values['fingerprint_key']!);
    final store = _NoReadKeyStore()..values.addAll(keys.values);
    final second = await startWith(store, startOver: true);
    addTearDown(second.engine.close);
    expect(second.startedFresh, isTrue);
    expect(store.values['ledger_db_key'], hasLength(32));
    expect(store.values['ledger_db_key'], isNot(oldDb));
    expect(store.values['fingerprint_key'], isNot(oldFingerprint));
    expect(await second.engine.watchLedger().first, isEmpty);
    final names = dir.listSync().map((e) => e.uri.pathSegments.last);
    expect(
      names.where((n) => n.startsWith('fincy.db.unreadable-')),
      hasLength(1),
    );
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

    test('recentDebitsProvider returns the three newest debits', () async {
      await app.engine.ingest([
        _sms('hdfc_upi_sent', receivedAt: DateTime.utc(2026, 12, 6)),
        _sms('sbi_upi_debit', receivedAt: DateTime.utc(2026, 12, 7)),
        _sms('icici_upi_debit', receivedAt: DateTime.utc(2026, 12, 8)),
        _sms('hdfc_upi_credit', receivedAt: DateTime.utc(2026, 12, 9)),
        _sms('axis_upi_debit'),
      ]);
      container
        ..listen(ledgerProvider, (_, _) {})
        ..listen(settledProvider, (_, _) {});
      await container.read(ledgerProvider.future);
      await container.read(settledProvider.future);
      final recent = container.read(recentDebitsProvider).requireValue;
      expect(recent.map((e) => e.amount.value), [149900, 12000, 25000]);
    });

    test(
      'recentDebitsProvider skips transfers, bills and excluded rows',
      () async {
        final c = ProviderContainer(
          overrides: [
            settledProvider.overrideWith((ref) => Stream.value(true)),
            ledgerOf([
              entry(id: 1, paise: 600000, ledgerClass: LedgerClass.transfer),
              entry(id: 2, paise: 700000, ledgerClass: LedgerClass.needsReview),
              entry(id: 3, paise: 11100),
              entry(
                id: 4,
                paise: 22200,
                ledgerClass: LedgerClass.income,
                direction: Direction.credit,
              ),
              entry(id: 5, paise: 33300),
              // Already split, or in a linked group: not offered again.
              entry(id: 6, paise: 44400, splitId: 's1'),
              entry(id: 7, paise: 55500, groupStatus: GroupStatus.suggested),
            ]),
          ],
        );
        addTearDown(c.dispose);
        c
          ..listen(ledgerProvider, (_, _) {})
          ..listen(settledProvider, (_, _) {});
        await c.read(ledgerProvider.future);
        await c.read(settledProvider.future);
        expect(c.read(recentDebitsProvider).requireValue.map((e) => e.id), [
          3,
          5,
        ]);
      },
    );

    test(
      'recentDebitsProvider lists nothing until the ledger is settled',
      () async {
        final settled = StreamController<bool>();
        addTearDown(settled.close);
        final c = ProviderContainer(
          overrides: [
            settledProvider.overrideWith((ref) => settled.stream),
            ledgerOf([entry(id: 3, paise: 11100)]),
          ],
        );
        addTearDown(c.dispose);
        c
          ..listen(ledgerProvider, (_, _) {})
          ..listen(settledProvider, (_, _) {})
          ..listen(recentDebitsProvider, (_, _) {});
        await c.read(ledgerProvider.future);
        settled.add(false);
        await Future<void>.delayed(Duration.zero);
        expect(c.read(recentDebitsProvider).hasValue, isFalse);
        settled.add(true);
        await Future<void>.delayed(Duration.zero);
        expect(c.read(recentDebitsProvider).requireValue.map((e) => e.id), [3]);
      },
    );

    test('monthSummaryProvider reads the engine for the month', () async {
      await app.engine.ingest([_sms('hdfc_upi_sent')]);
      container.listen(ledgerProvider, (_, _) {});
      await container.read(ledgerProvider.future);
      final summary = await container.read(
        monthSummaryProvider((year: 2026, month: 12)).future,
      );
      expect(summary.spend, const Paise(25000));
      expect(istYearMonth(DateTime.utc(2026, 11, 30, 18, 30)), (
        year: 2026,
        month: 12,
      ));
    });
  });
}
