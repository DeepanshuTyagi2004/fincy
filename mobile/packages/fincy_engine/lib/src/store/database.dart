import 'package:drift/drift.dart';

import 'tables.dart';

part 'database.g.dart';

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
