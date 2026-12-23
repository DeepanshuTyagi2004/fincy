/// One build of the ledger serves every caller at the same database state (#81).
library;

import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart'
    show
        ApplyInterceptor,
        QueryExecutor,
        QueryInterceptor,
        Value,
        driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/store/database.dart'
    show TransactionsCompanion;
import 'package:test/test.dart';

import 'support.dart';

/// Counts the reads of the whole ledger, and can hold or fail one build at its
/// second query (the user's decisions, read after the payments).
class _Probe extends QueryInterceptor {
  int fullReads = 0;
  bool failNext = false;
  Completer<void>? hold;
  Completer<void>? held;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    // The whole ledger: its only condition leaves out linked copies (#225).
    if (statement.contains('LEFT OUTER JOIN "txn_classification"') &&
        !statement.contains(' AND ')) {
      fullReads++;
    }
    if (statement.contains('FROM "user_decisions"')) {
      if (failNext) {
        failNext = false;
        throw StateError('boom');
      }
      final gate = hold;
      if (gate != null) {
        hold = null;
        held!.complete();
        await gate.future;
      }
    }
    return super.runSelect(executor, statement, args);
  }

  /// Holds the next build; [held] completes once it is waiting.
  Completer<void> holdNext() {
    held = Completer<void>();
    return hold = Completer<void>();
  }
}

Future<FincyEngine> _open(QueryExecutor executor) => FincyEngine.open(
  executor: executor,
  fullClassifyDelay: Duration.zero,
  parserBundleJson: bundleJson(),
  merchantsJson: merchantsJson(),
  shopWordsJson: shopWordsJson(),
  fingerprintKey: List<int>.generate(32, (i) => i),
);

final _now = DateTime.utc(2026, 6, 15, 12);

Future<int> _pay(FincyEngine engine, String payee, {int minutesAgo = 5}) =>
    engine.database
        .into(engine.database.transactions)
        .insert(
          TransactionsCompanion.insert(
            amountPaise: 12345,
            direction: 'debit',
            ledgerClass: 'spend',
            occurredAt: _now.subtract(Duration(minutes: minutesAgo)),
            bank: 'HDFC',
            counterparty: Value(payee),
            method: 'upi',
          ),
        );

Future<bool> _sees(FincyEngine engine, int id) async =>
    await engine.paymentById(id, now: () => _now) != null;

/// The latest value of a live stream, and a wait for one that fits.
class _Watch<T> {
  _Watch(Stream<T> stream) {
    _sub = stream.listen((value) {
      values.add(value);
      _changed.add(null);
    });
    addTearDown(_sub.cancel);
  }

  final values = <T>[];
  final _changed = StreamController<void>.broadcast();
  late final StreamSubscription<T> _sub;

  Future<T> until(bool Function(T value) fits) async {
    while (values.isEmpty || !fits(values.last)) {
      await _changed.stream.first;
    }
    return values.last;
  }
}

void main() {
  late _Probe probe;
  late FincyEngine engine;

  setUp(() async {
    probe = _Probe();
    engine = await _open(NativeDatabase.memory().interceptWith(probe));
    addTearDown(engine.close);
  });

  test('one write with every live stream listened builds once', () async {
    await _pay(engine, 'FIRST', minutesAgo: 60 * 24 * 3);
    final ledger = _Watch(engine.watchLedger());
    final questions = _Watch(engine.watchCategoryQuestions(now: () => _now));
    final today = _Watch(engine.watchTodayPayments(now: () => _now));
    final ranking = _Watch(engine.watchCategoryRanking(now: () => _now));
    await ledger.until((v) => v.length == 1);
    await questions.until((v) => v.length == 1);
    await today.until((v) => v.isEmpty);
    await ranking.until((v) => v.isNotEmpty);
    await pumpEventQueue();
    expect(probe.fullReads, 1);

    probe.fullReads = 0;
    final rankings = ranking.values.length;
    // A transaction, as ingest writes: the streams it wakes share too.
    await engine.database.transaction(() => _pay(engine, 'SECOND'));
    await ledger.until((v) => v.length == 2);
    await questions.until((v) => v.length == 1);
    await today.until((v) => v.length == 1);
    while (ranking.values.length == rankings) {
      await pumpEventQueue();
    }
    await engine.alertPlan(now: () => _now);
    await pumpEventQueue();
    expect(probe.fullReads, 1);
  });

  test('a write during a running build gets a fresh build', () async {
    await _pay(engine, 'FIRST');
    final gate = probe.holdNext();
    final ledger = _Watch(engine.watchLedger());
    await probe.held!.future;

    final second = await _pay(engine, 'SECOND');
    // Asked for after the write, while the older build still runs.
    expect(await _sees(engine, second), isTrue);
    gate.complete();
    expect(await ledger.until((v) => v.length == 2), hasLength(2));
    expect(await _sees(engine, second), isTrue);
  });

  test('a transaction reads its own writes and keeps nothing', () async {
    final first = await _pay(engine, 'FIRST');
    expect(await _sees(engine, first), isTrue);
    late int inside;
    await expectLater(
      engine.database.transaction(() async {
        inside = await _pay(engine, 'UNCOMMITTED');
        expect(await _sees(engine, inside), isTrue);
        throw StateError('roll back');
      }),
      throwsStateError,
    );
    expect(await _sees(engine, inside), isFalse);
  });

  test('a transaction does not wait for a build from outside it', () async {
    final first = await _pay(engine, 'FIRST');
    final gate = probe.holdNext();
    final outside = _sees(engine, first);
    await probe.held!.future;
    await engine.database
        .transaction(() async {
          expect(await _sees(engine, first), isTrue);
        })
        .timeout(const Duration(seconds: 10));
    gate.complete();
    expect(await outside, isTrue);
  });

  test('a failed build reaches every caller and is not kept', () async {
    final first = await _pay(engine, 'FIRST');
    final gate = probe.holdNext();
    final a = engine.alertPlan(now: () => _now);
    await probe.held!.future;
    final b = engine.alertPlan(now: () => _now);
    final failures = Future.wait([
      expectLater(a, throwsStateError),
      expectLater(b, throwsStateError),
    ]);
    await pumpEventQueue();
    gate.completeError(StateError('boom'));
    await failures;
    expect(await _sees(engine, first), isTrue);

    probe.failNext = true;
    await _pay(engine, 'SECOND');
    await expectLater(engine.alertPlan(now: () => _now), throwsStateError);
    expect((await engine.alertPlan(now: () => _now)).show, hasLength(2));
  });

  test('nothing of the ledger survives a wipe or a close', () async {
    final first = await _pay(engine, 'FIRST');
    final ledger = _Watch(engine.watchLedger());
    await ledger.until((v) => v.length == 1);
    await engine.wipe();
    await ledger.until((v) => v.isEmpty);
    expect(await _sees(engine, first), isFalse);
    await engine.close();
    await expectLater(engine.alertPlan(), throwsA(anything));
  });

  test('a write drift is not told about is still read', () async {
    final first = await _pay(engine, 'FIRST');
    expect(await _sees(engine, first), isTrue);
    await engine.database.customStatement('DELETE FROM transactions');
    expect(await _sees(engine, first), isFalse);
  });

  test('a write on another connection is read', () async {
    final dir = Directory.systemTemp.createTempSync('fincy_shared');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/ledger.db');
    final app = await _open(NativeDatabase(file));
    addTearDown(app.close);
    await _pay(app, 'FIRST');
    final ledger = _Watch(app.watchLedger());
    await ledger.until((v) => v.length == 1);

    // As the notification popup does: a second database on the same file.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final popup = await _open(NativeDatabase(file));
    addTearDown(popup.close);
    await _pay(popup, 'SECOND');
    app.notifyExternalWrite();
    expect(await ledger.until((v) => v.length == 2), hasLength(2));
  });

  test('a caller cannot change what another one reads', () async {
    final fixture = loadFixtures().firstWhere(
      (f) => f['name'] == 'hdfc_upi_sent',
    );
    await engine.ingest([smsFromFixture(fixture)]);
    await _pay(engine, 'NEW');
    final mine = _Watch(engine.watchLedger());
    final first = await mine.until((v) => v.length == 2);
    final order = [for (final e in first) e.id];
    final read = first.firstWhere((e) => e.channels.isNotEmpty);
    expect(() => read.channels.clear(), throwsUnsupportedError);
    first
      ..sort((a, b) => a.id.compareTo(b.id))
      ..removeLast();
    final theirs = _Watch(engine.watchLedger());
    final second = await theirs.until((v) => v.isNotEmpty);
    expect([for (final e in second) e.id], order);
  });
}
