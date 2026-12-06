import 'dart:math' show max;

import '../ingest/incoming_sms.dart';
import '../parse/parser.dart';
import '../ports.dart';
import '../store/database.dart';
import 'ingest.dart';

/// Cumulative counts for one import run.
final class ImportProgress {
  const ImportProgress({
    required this.scanned,
    required this.admitted,
    required this.parsed,
    required this.duplicates,
    required this.rejected,
    required this.unknown,
    required this.nonFinancial,
    required this.done,
  });

  final int scanned;
  final int admitted;
  final int parsed;
  final int duplicates;
  final int rejected;
  final int unknown;
  final int nonFinancial;
  final bool done;
}

/// Where the history import stands, from the stored cursors.
typedef ImportState = ({bool backfillDone, int? lowestId, int? highestId});

Future<ImportState> readImportState(FincyDatabase db) async => (
  backfillDone: (await db.cursor(smsBackfillDone)) == 1,
  lowestId: await db.cursor(smsBackfillLow),
  highestId: await db.cursor(smsCatchupHigh),
);

final class _Run {
  _Run(this.db, this.parser, this.key);

  final FincyDatabase db;
  final Parser parser;
  final List<int> key;

  int scanned = 0;
  int admitted = 0;
  final counts = <IngestResult, int>{};

  ImportProgress progress({bool done = false}) => ImportProgress(
    scanned: scanned,
    admitted: admitted,
    parsed: counts[IngestResult.parsed] ?? 0,
    duplicates: counts[IngestResult.duplicate] ?? 0,
    rejected: counts[IngestResult.rejected] ?? 0,
    unknown: counts[IngestResult.unknown] ?? 0,
    nonFinancial: counts[IngestResult.nonFinancial] ?? 0,
    done: done,
  );

  /// Ingests a page and writes its cursors in one transaction, so a crash or
  /// a thrown error never leaves a cursor past messages that were not saved.
  /// Each `ingestOne` transaction nests as a savepoint inside this one.
  Future<void> commitPage(SmsPage page, Future<void> Function() cursors) async {
    final pageCounts = <IngestResult, int>{};
    await db.transaction(() async {
      for (final IncomingSms sms in page.admitted) {
        final result = await ingestOne(db, parser, key, sms);
        pageCounts.update(result, (n) => n + 1, ifAbsent: () => 1);
      }
      await cursors();
    });
    // Counted only after the commit, so a rolled-back page adds nothing.
    scanned += page.scanned;
    admitted += page.admitted.length;
    pageCounts.forEach(
      (result, n) => counts.update(result, (t) => t + n, ifAbsent: () => n),
    );
  }
}

/// Walks the inbox newest to oldest from the stored low cursor, until the
/// archive runs dry. Marks the backfill done but emits no final `done`.
Stream<ImportProgress> _backfillPass(
  _Run run,
  SmsArchive archive,
  int limit,
) async* {
  final db = run.db;
  while (true) {
    final low = await db.cursor(smsBackfillLow);
    final page = await archive.pageBefore(low, limit);
    if (page.scanned == 0) {
      await db.setCursor(smsBackfillDone, 1);
      return;
    }
    await run.commitPage(page, () async {
      // A page must go strictly lower, or the walk would never end.
      if (low != null && page.lowestId! >= low) {
        throw StateError('backfill page did not move the cursor down');
      }
      // First page seeds the catch-up mark; later pages leave it alone.
      if (await db.cursor(smsCatchupHigh) == null) {
        await db.setCursor(smsCatchupHigh, page.highestId!);
      }
      await db.setCursorIfLower(smsBackfillLow, page.lowestId!);
    });
    yield run.progress();
  }
}

/// How many ids below the high cursor a catch-up reads again.
///
/// Android's SMS table uses `INTEGER PRIMARY KEY` without `AUTOINCREMENT`, so
/// after the newest message is deleted the next one reuses its id, which can
/// sit at or below the high cursor. Reading strictly above the cursor would
/// skip it for good. Re-reading the last 50 ids catches a reuse after a few
/// deletions; the rows already stored are deduped by (inbox id, date). A reuse
/// that falls further back than this window is not caught.
const int catchUpOverlap = 50;

/// Reads messages newer than the high cursor, oldest first, until none are
/// left. The first page starts [catchUpOverlap] ids below the cursor; every
/// later page continues from the last id read. The cursor itself only ever
/// moves up, so the overlap changes where reading starts, never what is
/// recorded as done.
Stream<ImportProgress> _catchUpPass(
  _Run run,
  SmsArchive archive,
  int limit,
) async* {
  final db = run.db;
  final high = await db.cursor(smsCatchupHigh) ?? 0;
  var from = max(high - catchUpOverlap, 0);
  while (true) {
    final page = await archive.pageAfter(from, limit);
    if (page.scanned == 0) return;
    final readFrom = from;
    await run.commitPage(page, () async {
      if (page.highestId! <= readFrom) {
        throw StateError('catch-up page did not move the cursor up');
      }
      await db.setCursorIfHigher(smsCatchupHigh, page.highestId!);
    });
    from = page.highestId!;
    yield run.progress();
  }
}

/// Walks the inbox newest to oldest from the stored low cursor.
Stream<ImportProgress> runBackfill(
  FincyDatabase db,
  Parser parser,
  List<int> key,
  SmsArchive archive,
  int pageLimit,
) async* {
  final run = _Run(db, parser, key);
  yield* _backfillPass(run, archive, pageLimit);
  yield run.progress(done: true);
}

/// Reads messages newer than the high cursor, oldest first. Finishes an
/// unfinished backfill first, then catches up on what arrived meanwhile.
Stream<ImportProgress> runCatchUp(
  FincyDatabase db,
  Parser parser,
  List<int> key,
  SmsArchive archive,
  int pageLimit,
) async* {
  final run = _Run(db, parser, key);
  if ((await db.cursor(smsBackfillDone)) != 1) {
    yield* _backfillPass(run, archive, pageLimit);
  }
  yield* _catchUpPass(run, archive, pageLimit);
  yield run.progress(done: true);
}
