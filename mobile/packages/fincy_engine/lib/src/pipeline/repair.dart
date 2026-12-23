import 'package:drift/drift.dart';

import '../domain/counterparty.dart';
import '../domain/money.dart';
import '../domain/transaction.dart';
import '../ingest/channel.dart';
import '../parse/parser.dart';
import '../reconcile/payee.dart';
import '../store/database.dart';
import 'ingest.dart';

/// Bundles before version 8 could store a word as the bank reference
/// ("Reference number 6345..." gave "number"), so unrelated payments of one
/// amount were joined into one row. This clears every reference without a
/// digit and gives each joined message its own payment again, from the facts
/// its event kept (the text is never stored). The row keeps its first message,
/// with that message's facts again, and everything the user decided about it.
/// Returns how many messages it moved; a second run finds none.
Future<int> repairFakeReferences(
  FincyDatabase db,
  Parser parser,
  PayeeBook payees,
) => db.transaction(() async {
  const fake = "reference IS NOT NULL AND reference NOT GLOB '*[0-9]*'";
  // Every message that joined a row holding an earlier one with the same fake
  // reference. A statement row matches by day and amount, not by this path.
  final joined = await db
      .customSelect(
        'SELECT e.* FROM source_events e JOIN txn_events l '
        'ON l.event_id = e.id WHERE e.$fake AND e.channel <> ?1 '
        'AND EXISTS (SELECT 1 FROM txn_events l2 JOIN source_events e2 '
        'ON e2.id = l2.event_id WHERE l2.txn_id = l.txn_id '
        'AND e2.id < e.id AND e2.reference = e.reference) ORDER BY e.id',
        variables: [Variable(Channel.statement.name)],
        readsFrom: {db.sourceEvents, db.txnEvents},
      )
      .map((row) => db.sourceEvents.map(row.data))
      .get();
  for (final table in ['source_events', 'transactions']) {
    await db.customStatement('UPDATE $table SET reference = NULL WHERE $fake');
  }
  final kept = <int>{};
  for (final e in joined) {
    final link = await (db.select(
      db.txnEvents,
    )..where((l) => l.eventId.equals(e.id))).getSingle();
    kept.add(link.txnId);
    await db.unlinkEvent(e.id);
  }
  for (final id in kept) {
    await _restoreFacts(db, id);
  }
  for (final e in joined) {
    final channel = Channel.values.byName(e.channel);
    final upi = e.upiId;
    final name = e.counterparty;
    await recordTransaction(
      db,
      parser,
      payees,
      e.id,
      TransactionFacts(
        amount: Paise(e.amountPaise!),
        direction: Direction.values.byName(e.direction!),
        occurredAt: e.occurredAt!.toUtc(),
        bank: e.bank!,
        method: PaymentMethod.values.byName(e.method!),
        accountLast4: e.accountLast4,
        counterparty: name == null ? null : CounterpartyName.tryFrom(name),
        upiId: upi == null ? null : UpiId.tryParse(upi),
      ),
      parser.isCompanionTemplate(e.templateId!),
      channel: channel,
      unlisted: channel == Channel.sms && parser.senderCode(e.sender) == null,
      templateId: e.templateId!,
      unclear: e.reason == unclearReason,
      app: channel == Channel.notification ? e.sender : null,
    );
  }
  return joined.length;
});

/// Writes the facts of the messages transaction [txnId] still has over what a
/// message that is gone from it left there. An SMS knows best, then the first
/// message; the others fill what those lack.
Future<void> _restoreFacts(FincyDatabase db, int txnId) async {
  final events =
      await (db.select(db.sourceEvents)
            ..where(
              (e) => e.id.isInQuery(
                db.selectOnly(db.txnEvents)
                  ..addColumns([db.txnEvents.eventId])
                  ..where(db.txnEvents.txnId.equals(txnId)),
              ),
            )
            ..orderBy([
              (e) => OrderingTerm.desc(e.channel.equals(Channel.sms.name)),
              (e) => OrderingTerm.asc(e.id),
            ]))
          .get();
  String? first(String? Function(SourceEvent e) of) =>
      events.map(of).nonNulls.firstOrNull;
  final best = events.first;
  await (db.update(db.transactions)..where((t) => t.id.equals(txnId))).write(
    TransactionsCompanion(
      occurredAt: Value(best.occurredAt!),
      bank: Value(best.bank!),
      method: Value(best.method!),
      accountLast4: Value(first((e) => e.accountLast4)),
      counterparty: Value(first((e) => e.counterparty)),
      upiId: Value(first((e) => e.upiId)),
      reference: Value(first((e) => e.reference)),
    ),
  );
}
