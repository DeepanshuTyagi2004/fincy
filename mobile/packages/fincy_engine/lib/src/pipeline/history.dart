import 'dart:math' show max;

import '../ingest/incoming_sms.dart';
import '../parse/outcome.dart';
import '../reconcile/payee.dart';
import '../parse/parser.dart';
import '../ports.dart';
import '../store/database.dart';
import 'ingest.dart';
import 'repair.dart';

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
  _Run(
    this.db,
    this.parser,
    this.payees,
    this.key,
    this.onChange, {
    this.rescan = false,
    this.typed,
  });

  final FincyDatabase db;
  final Parser parser;
  final PayeeBook payees;
  final List<int> key;

  /// Called, before the page commits, for every message that wrote a row,
  /// with the transaction it wrote or updated (null: it wrote an event only).
  final void Function(int? txnId) onChange;

  /// Messages were read before; see `ingestOne`.
  final bool rescan;

  /// What the user had typed in before the run; see `ingestOne`.
  final List<TxnRow>? typed;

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
        final (:result, :txnId) = await ingestOne(
          db,
          parser,
          payees,
          key,
          sms,
          rescan: rescan,
          typed: typed,
        );
        if (ingestWroteRows(result)) onChange(txnId);
        pageCounts.update(result, (n) => n + 1, ifAbsent: () => 1);
      }
      await cursors();
    });
    // Counted only after the commit, so a rolled-back page adds nothing.
    scanned += page.scanned;
    admitted += page.admitted.length;
    _add(pageCounts);
  }

  void _add(Map<IngestResult, int> more) => more.forEach(
    (result, n) => counts.update(result, (t) => t + n, ifAbsent: () => n),
  );

  /// The catch-up overlap probe (see `_catchUpPass`). Counted only after the
  /// commit, like a page.
  Future<void> probeOverlap(SmsArchive archive, int high) async {
    final page = await archive.pageAfter(
      max(high - catchUpOverlap, 0),
      catchUpOverlap,
    );
    final found = <IngestResult, int>{};
    var fresh = 0;
    await db.transaction(() async {
      for (final sms in page.admitted) {
        final id = sms.inboxId;
        if (id == null || id > high) continue;
        final outcome = parser.parse(sms);
        if (outcome is NonFinancial) continue;
        final (:result, :txnId) = await ingestOne(
          db,
          parser,
          payees,
          key,
          sms,
          outcome: outcome,
        );
        if (result == IngestResult.duplicate) continue;
        onChange(txnId);
        found.update(result, (n) => n + 1, ifAbsent: () => 1);
        fresh++;
      }
    });
    scanned += fresh;
    admitted += fresh;
    _add(found);
  }
}

/// Walks the inbox newest to oldest from the stored low cursor, until the
/// archive runs dry. Marks the backfill done but emits no final `done`.
///
/// The first page of a first-ever walk records [bundleVersion] as the version
/// the inbox was read with. The stored value only ever goes down here, so a
/// walk that starts under an old bundle and ends under a new one still owes a
/// rescan, and a walk over a finished backfill changes nothing.
Stream<ImportProgress> _backfillPass(
  _Run run,
  SmsArchive archive,
  int limit,
  int bundleVersion,
) async* {
  final db = run.db;
  while (true) {
    final low = await db.cursor(smsBackfillLow);
    final page = await archive.pageBefore(low, limit);
    if (page.scanned == 0) {
      // An empty first page proves nothing: Android answers an empty cursor
      // while a just-granted READ_SMS has not reached the SMS provider. Only
      // a walk that has read something ends the backfill; an inbox that is
      // really empty is asked again on the next run, which is cheap.
      if (low != null) await db.setCursor(smsBackfillDone, 1);
      return;
    }
    await run.commitPage(page, () async {
      // A page must go strictly lower, or the walk would never end.
      if (low != null && page.lowestId! >= low) {
        throw StateError('backfill page did not move the cursor down');
      }
      // First page seeds the catch-up mark; later pages leave it alone.
      if (low == null) {
        await db.setCursorIfLower(bundleVersionScanned, bundleVersion);
      }
      if (await db.cursor(smsCatchupHigh) == null) {
        await db.setCursor(smsCatchupHigh, page.highestId!);
      }
      await db.setCursorIfLower(smsBackfillLow, page.lowestId!);
    });
    yield run.progress();
  }
}

/// How many ids below the high cursor the overlap probe reads.
///
/// Android's SMS table uses `INTEGER PRIMARY KEY` without `AUTOINCREMENT`, so
/// after the newest message is deleted the next one reuses its id, which can
/// sit at or below the high cursor. Reading strictly above the cursor would
/// skip it for good. Before each catch-up, one probe page of the last 50 ids
/// below the cursor looks for such a message (see [_catchUpPass]); rows already
/// stored are deduped by (inbox id, date). A reuse that falls further back than
/// this window is not caught.
const int catchUpOverlap = 50;

/// Reads messages newer than the high cursor, oldest first, until none are
/// left. The main pass reads strictly above the cursor, so its counts and
/// cursor rules are those of any other page: the cursor only ever moves up.
///
/// Before it, when a high cursor exists, one overlap probe reads
/// `pageAfter(max(high - catchUpOverlap, 0), catchUpOverlap)` and considers
/// only admitted messages with an inbox id at or below the cursor (higher ids
/// are left to the main pass). A message that parses as non-financial is
/// skipped entirely: it is not stored, so it can never dedupe, and counting
/// it would bump `ingest_stats` again on every catch-up. Trade-off: a
/// non-financial message that lands on a reused id is not counted in that
/// parser-health counter. Any other message is ingested; a duplicate adds
/// nothing, and anything new counts as one scanned and one admitted message
/// plus its result. The probe's own page counts are not added and it writes
/// no cursor.
Stream<ImportProgress> _catchUpPass(
  _Run run,
  SmsArchive archive,
  int limit,
) async* {
  final db = run.db;
  final stored = await db.cursor(smsCatchupHigh);
  if (stored != null) await run.probeOverlap(archive, stored);
  var from = stored ?? 0;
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

/// Walks the inbox newest to oldest from the stored low cursor, then
/// [classify]s the ledger before the final `done`.
Stream<ImportProgress> runBackfill(
  FincyDatabase db,
  Parser parser,
  PayeeBook payees,
  List<int> key,
  SmsArchive archive,
  int pageLimit,
  Future<void> Function() classify,
  int bundleVersion, {
  required void Function(int? txnId) onChange,
}) async* {
  final run = _Run(db, parser, payees, key, onChange);
  final end = _ClassifyAtEnd(classify);
  try {
    yield* _backfillPass(run, archive, pageLimit, bundleVersion);
    await end.finish();
  } finally {
    await end.afterAbort();
  }
  yield run.progress(done: true);
}

/// Reads messages newer than the high cursor, oldest first. Finishes an
/// unfinished backfill first, then catches up on what arrived meanwhile.
Stream<ImportProgress> runCatchUp(
  FincyDatabase db,
  Parser parser,
  PayeeBook payees,
  List<int> key,
  SmsArchive archive,
  int pageLimit,
  Future<void> Function() classify,
  int bundleVersion, {
  required void Function(int? txnId) onChange,
}) async* {
  final run = _Run(db, parser, payees, key, onChange);
  final end = _ClassifyAtEnd(classify);
  try {
    // Nothing new in the inbox: no reads, writes or classify (#134).
    if (await _inboxUnchanged(db, archive)) {
      yield run.progress(done: true);
      return;
    }
    if ((await db.cursor(smsBackfillDone)) != 1) {
      yield* _backfillPass(run, archive, pageLimit, bundleVersion);
    }
    yield* _catchUpPass(run, archive, pageLimit);
    await end.finish();
    await _rememberTop(db, archive);
  } finally {
    await end.afterAbort();
  }
  yield run.progress(done: true);
}

/// The archive's newest row, or null when it cannot say. A failing `top()`
/// is not an error here: the normal catch-up reads the inbox itself and
/// reports a real failure (a revoked permission) in its own way.
Future<SmsTop?> _topOf(SmsArchive archive) async {
  if (archive is! SmsInboxTop) return null;
  try {
    return await (archive as SmsInboxTop).top();
  } on Object {
    return null;
  }
}

/// True when the backfill is done and the inbox top is the very row the last
/// catch-up ended on: same id and same received time (an id the platform
/// reused for a new message differs in time).
Future<bool> _inboxUnchanged(FincyDatabase db, SmsArchive archive) async {
  final top = await _topOf(archive);
  return top != null &&
      (await db.cursor(smsBackfillDone)) == 1 &&
      top.id == await db.cursor(smsCatchupHigh) &&
      top.receivedAtMillis == await db.cursor(smsCatchupHighAt);
}

/// Stores the top's time once the high cursor has reached the top's id.
Future<void> _rememberTop(FincyDatabase db, SmsArchive archive) async {
  final top = await _topOf(archive);
  if (top != null && top.id == await db.cursor(smsCatchupHigh)) {
    await db.setCursor(smsCatchupHighAt, top.receivedAtMillis);
  }
}

/// True when the backfill finished before and the bundle has grown since the
/// last full read of the inbox.
Future<bool> bundleNeedsRescan(FincyDatabase db, int bundleVersion) async =>
    (await db.cursor(smsBackfillDone)) == 1 &&
    (await db.cursor(bundleVersionScanned) ?? 0) < bundleVersion;

/// Reads the whole inbox again, newest to oldest, with the current bundle.
/// Messages already stored are skipped, `unknown` and `rejected` skeletons
/// that now parse are upgraded, what an older bundle misread is repaired, and
/// no backfill cursor moves. Records the
/// bundle version only after [classify] has run, so a failed run repeats.
Stream<ImportProgress> runRescan(
  FincyDatabase db,
  Parser parser,
  PayeeBook payees,
  List<int> key,
  SmsArchive archive,
  int pageLimit,
  Future<void> Function() classify,
  int bundleVersion, {
  required void Function(int? txnId) onChange,
}) async* {
  final run = _Run(
    db,
    parser,
    payees,
    key,
    onChange,
    rescan: true,
    typed: await typedEntries(db),
  );
  final end = _ClassifyAtEnd(classify);
  int? before;
  try {
    if (await repairFakeReferences(db, parser, payees) > 0) onChange(null);
    while (true) {
      final page = await archive.pageBefore(before, pageLimit);
      if (page.scanned == 0) break;
      final from = before;
      await run.commitPage(page, () async {
        if (from != null && page.lowestId! >= from) {
          throw StateError('rescan page did not move the cursor down');
        }
      });
      before = page.lowestId;
      yield run.progress();
    }
    await end.finish();
  } finally {
    await end.afterAbort();
  }
  // An empty answer proves nothing (see `_backfillPass`): ask again next time.
  if (before != null) await db.setCursor(bundleVersionScanned, bundleVersion);
  yield run.progress(done: true);
}

/// Classifies the ledger when a history run ends, however it ends. Pages
/// commit raw rows, so a run that is cancelled or fails would otherwise leave
/// every row it read counted at its raw class.
final class _ClassifyAtEnd {
  _ClassifyAtEnd(this._classify);

  final Future<void> Function() _classify;
  bool _attempted = false;

  /// The classify of a run that finished: a failure is the run's failure.
  Future<void> finish() {
    _attempted = true;
    return _classify();
  }

  /// The classify of a run that did not finish. It must not replace the
  /// error that stopped the run, so its own failure is dropped: the engine
  /// classifies again on the next read, because it knows the run aborted.
  Future<void> afterAbort() async {
    if (_attempted) return;
    _attempted = true;
    try {
      await _classify();
    } on Object {
      return;
    }
  }
}
