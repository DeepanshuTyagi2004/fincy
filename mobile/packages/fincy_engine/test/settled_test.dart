import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:test/test.dart';

import 'history_archive.dart';
import 'support.dart';

/// The ledger is settled when no history run is going and every transaction
/// is classified; a run always classifies at its end, however it ends.
void main() {
  late FincyEngine engine;
  final at = DateTime.utc(2026, 12, 5, 10);

  setUp(() async {
    engine = await FincyEngine.open(
      executor: NativeDatabase.memory(),
      parserBundleJson: bundleJson(),
      merchantsJson: merchantsJson(),
      shopWordsJson: shopWordsJson(),
      fingerprintKey: List<int>.generate(32, (i) => i),
    );
  });
  tearDown(() => engine.close());

  IncomingSms sms(String body, int id, {int minute = 0}) => IncomingSms(
    sender: 'AD-HDFCBK',
    body: RawText(body),
    receivedAt: at.add(Duration(minutes: minute)),
    inboxId: id,
  );

  /// Ids 3 and 4 are the user's own transfer; 1 and 2 are plain debits.
  FakeArchive inbox() => FakeArchive([
    (
      id: 4,
      sms: sms('Rs 300.00 credited to A/c XX2222 from ASHA RAO', 4, minute: 2),
    ),
    (id: 3, sms: sms('Rs 300.00 debited from A/c XX1111 towards ASHA RAO', 3)),
    (
      id: 2,
      sms: sms('Rs 100.00 debited from A/c XX1111 towards SHOP', 2, minute: 9),
    ),
    (
      id: 1,
      sms: sms('Rs 100.00 debited from A/c XX1111 towards KIOSK', 1, minute: 5),
    ),
  ]);

  Future<int> unclassified() async {
    final row = await engine.database
        .customSelect(
          'SELECT COUNT(*) AS n FROM transactions t '
          'LEFT JOIN txn_classification c ON c.txn_id = t.id '
          'WHERE c.txn_id IS NULL',
        )
        .getSingle();
    return row.read<int>('n');
  }

  test('cancelled backfill classifies what it imported', () async {
    await engine.backfill(inbox(), pageLimit: 2).first; // cancels after page 1
    expect(await unclassified(), 0);
    final summary = await engine.monthSummary(2026, 12);
    expect(summary.spend, const Paise(0));
    expect(summary.income, const Paise(0));
    expect(summary.settled, isTrue);
  });

  test('a backfill that throws on page 2 classifies page 1', () async {
    final archive = inbox()
      ..onPage = (n) {
        if (n == 2) throw StateError('read failed');
      };
    await expectLater(
      engine.backfill(archive, pageLimit: 2).drain<void>(),
      throwsStateError,
    );
    expect(await unclassified(), 0);
    expect((await engine.monthSummary(2026, 12)).spend, const Paise(0));
  });

  test('catch-up and rescan classify when cancelled or failed', () async {
    await engine.backfill(inbox(), pageLimit: 10).drain<void>();
    final more = FakeArchive([
      for (var i = 5; i <= 8; i++)
        (id: i, sms: sms('Rs 10.00 debited from A/c XX1111 towards S$i', i)),
    ]);
    await engine.catchUp(more, pageLimit: 2).first;
    expect(await unclassified(), 0);

    final failing = FakeArchive([
      for (var i = 9; i <= 12; i++)
        (id: i, sms: sms('Rs 10.00 debited from A/c XX1111 towards S$i', i)),
    ])..onPage = (n) => n >= 3 ? throw StateError('read failed') : null;
    await expectLater(
      engine.catchUp(failing, pageLimit: 2).drain<void>(),
      throwsStateError,
    );
    expect(await unclassified(), 0);

    final rescanArchive = FakeArchive([
      for (var i = 13; i <= 16; i++)
        (id: i, sms: sms('Rs 10.00 debited from A/c XX1111 towards S$i', i)),
    ]);
    await engine.rescan(rescanArchive, pageLimit: 2).first;
    expect(await unclassified(), 0);
  });

  test('a failing classify does not hide the run error', () async {
    final archive = inbox()
      ..onPage = (n) {
        if (n == 2) throw StateError('read failed');
      };
    final run = engine.backfill(archive, pageLimit: 2);
    await engine.database.customStatement(
      'CREATE TRIGGER no_class BEFORE INSERT ON txn_classification '
      "BEGIN SELECT RAISE(ABORT, 'classify broke'); END",
    );
    await expectLater(
      run.drain<void>(),
      throwsA(
        isA<StateError>().having((e) => e.message, 'message', 'read failed'),
      ),
    );
    // The run aborted before classifying: the next read repairs the ledger.
    await engine.database.customStatement('DROP TRIGGER no_class');
    expect((await engine.monthSummary(2026, 12)).spend, const Paise(0));
    expect(await unclassified(), 0);
  });

  test(
    'a failing classify at the end of a finished run is its failure',
    () async {
      await engine.database.customStatement(
        'CREATE TRIGGER no_class BEFORE INSERT ON txn_classification '
        "BEGIN SELECT RAISE(ABORT, 'classify broke'); END",
      );
      await expectLater(
        engine.backfill(inbox(), pageLimit: 10).drain<void>(),
        throwsA(
          isNot(isA<StateError>().having((e) => e.message, 'm', 'read failed')),
        ),
      );
    },
  );

  test('watchSettled is false during a run and true after', () async {
    final seen = <bool>[];
    final sub = engine.watchSettled().listen(seen.add);
    await pumpEvents();
    expect(seen, [true]);

    await engine.backfill(inbox(), pageLimit: 2).drain<void>();
    await pumpEvents();
    await sub.cancel();
    expect(seen, [true, false, true]);
    expect(await engine.isSettled(), isTrue);
  });

  test('watchSettled repairs rows an aborted run left unclassified', () async {
    await engine.database.customStatement(
      'CREATE TRIGGER no_class BEFORE INSERT ON txn_classification '
      "BEGIN SELECT RAISE(ABORT, 'classify broke'); END",
    );
    await expectLater(
      engine.backfill(inbox(), pageLimit: 10).drain<void>(),
      throwsA(anything),
    );
    await engine.database.customStatement('DROP TRIGGER no_class');
    expect(await unclassified(), greaterThan(0));

    expect(await engine.watchSettled().first, isTrue);
    expect(await unclassified(), 0);
  });

  test('a failed read does not end the settled stream', () async {
    await engine.database.customStatement(
      'CREATE TRIGGER no_class BEFORE INSERT ON txn_classification '
      "BEGIN SELECT RAISE(ABORT, 'classify broke'); END",
    );
    await expectLater(
      engine.backfill(inbox(), pageLimit: 10).drain<void>(),
      throwsA(anything),
    );
    final seen = <bool>[];
    final errors = <Object>[];
    // The first read repairs the unclassified rows, and fails.
    final sub = engine.watchSettled().listen(seen.add, onError: errors.add);
    await pumpEvents();
    expect(errors, isNotEmpty);
    expect(seen, isEmpty);

    // The next change is still delivered.
    await engine.database.customStatement('DROP TRIGGER no_class');
    engine.notifyExternalWrite();
    await pumpEvents();
    await sub.cancel();
    expect(seen, [true]);
  });

  test('monthSummary.settled is false mid-run', () async {
    final summaries = <MonthSummary>[];
    await for (final _ in engine.backfill(inbox(), pageLimit: 2)) {
      summaries.add(await engine.monthSummary(2026, 12));
    }
    final last = await engine.monthSummary(2026, 12);
    expect(summaries.map((s) => s.settled), [false, false, false]);
    expect(summaries.first.spend, isNot(const Paise(0)));
    expect(last.settled, isTrue);
  });

  test('rows with no classification row are not settled', () async {
    await engine.backfill(inbox(), pageLimit: 10).drain<void>();
    expect(await engine.isSettled(), isTrue);
    await engine.database.customStatement('DELETE FROM txn_classification');
    expect(await engine.isSettled(), isFalse);
    expect((await engine.monthSummary(2026, 12)).settled, isFalse);
  });
}

Future<void> pumpEvents() =>
    Future<void>.delayed(const Duration(milliseconds: 50));
