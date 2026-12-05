import 'package:drift/drift.dart';

part 'database.g.dart';

// coverage:ignore-start
// Table definitions are read by drift_dev at build time and never run.
@TableIndex(name: 'source_events_fingerprint', columns: {#fingerprint})
@TableIndex(name: 'source_events_reference', columns: {#reference})
class SourceEvents extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get sender => text()();
  IntColumn get inboxId => integer().nullable()();
  TextColumn get fingerprint => text()();
  DateTimeColumn get receivedAt => dateTime()();

  /// `parsed`, `rejected` or `unknown`.
  TextColumn get outcome => text()();
  TextColumn get reason => text().nullable()();
  IntColumn get bundleVersion => integer().nullable()();
  TextColumn get templateId => text().nullable()();
  IntColumn get templateRev => integer().nullable()();

  IntColumn get amountPaise => integer().nullable()();
  TextColumn get direction => text().nullable()();
  DateTimeColumn get occurredAt => dateTime().nullable()();
  TextColumn get bank => text().nullable()();
  TextColumn get accountLast4 => text().nullable()();
  TextColumn get counterparty => text().nullable()();
  TextColumn get upiId => text().nullable()();
  TextColumn get reference => text().nullable()();
  TextColumn get method => text().nullable()();
}

@DataClassName('TxnRow')
@TableIndex(name: 'transactions_occurred_at', columns: {#occurredAt})
class Transactions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get amountPaise => integer()();
  TextColumn get direction => text()();
  TextColumn get ledgerClass => text()();
  DateTimeColumn get occurredAt => dateTime()();
  TextColumn get bank => text()();
  TextColumn get accountLast4 => text().nullable()();
  TextColumn get counterparty => text().nullable()();
  TextColumn get upiId => text().nullable()();
  TextColumn get reference => text().nullable()();
  TextColumn get method => text()();
}

class TxnEvents extends Table {
  IntColumn get txnId => integer()();
  IntColumn get eventId => integer()();

  @override
  Set<Column<Object>> get primaryKey => {txnId, eventId};
}

class IngestStats extends Table {
  /// `NonFinancialKind.name`.
  TextColumn get kind => text()();
  IntColumn get count => integer()();

  @override
  Set<Column<Object>> get primaryKey => {kind};
}

// coverage:ignore-end

@DriftDatabase(tables: [SourceEvents, Transactions, TxnEvents, IngestStats])
class FincyDatabase extends _$FincyDatabase {
  FincyDatabase(super.e);

  @override
  int get schemaVersion => 1;

  /// True if [inboxId] was already ingested, or the same [fingerprint] arrived
  /// within [window] of [receivedAt].
  Future<bool> isDuplicate({
    required int? inboxId,
    required String fingerprint,
    required DateTime receivedAt,
    required Duration window,
  }) async {
    final sameInbox = inboxId == null
        ? const Constant(false)
        : sourceEvents.inboxId.equals(inboxId);
    final sameText =
        sourceEvents.fingerprint.equals(fingerprint) &
        sourceEvents.receivedAt.isBetweenValues(
          receivedAt.subtract(window),
          receivedAt.add(window),
        );
    final hit =
        await (select(sourceEvents)
              ..where((e) => sameInbox | sameText)
              ..limit(1))
            .get();
    return hit.isNotEmpty;
  }

  /// Transactions already linked to an event carrying [reference].
  Future<List<TxnRow>> transactionsWithReference(String reference) {
    final query = select(transactions).join([
      innerJoin(txnEvents, txnEvents.txnId.equalsExp(transactions.id)),
      innerJoin(sourceEvents, sourceEvents.id.equalsExp(txnEvents.eventId)),
    ])..where(sourceEvents.reference.equals(reference));
    return query.map((row) => row.readTable(transactions)).get();
  }

  Future<void> countNonFinancial(String kind) => into(ingestStats).insert(
    IngestStatsCompanion.insert(kind: kind, count: 1),
    onConflict: DoUpdate(
      (old) =>
          IngestStatsCompanion.custom(count: old.count + const Constant(1)),
    ),
  );
}
