import 'package:drift/drift.dart';

import '../domain/money.dart';
import '../domain/transaction.dart';
import '../ingest/event_identity.dart';
import '../ingest/incoming_sms.dart';
import '../parse/outcome.dart';
import '../parse/parser.dart';
import '../reconcile/reconciler.dart';
import '../store/database.dart';

enum IngestResult { parsed, duplicate, nonFinancial, rejected, unknown }

// ponytail: 120 s covers the same SMS delivered twice; widen or use the inbox
// id alone if devices redeliver later.
const Duration _duplicateWindow = Duration(seconds: 120);

/// Parses one message and writes its rows, all in one database transaction.
/// A caller that already parsed [sms] passes the result as [outcome] to skip
/// the second parse.
// ponytail: no dead-letter handling; a throw aborts this message's writes and
// propagates. Add a failed-events table and retry if that proves too blunt.
Future<IngestResult> ingestOne(
  FincyDatabase db,
  Parser parser,
  List<int> fingerprintKey,
  IncomingSms sms, {
  ParseOutcome? outcome,
}) {
  final resolved = outcome ?? parser.parse(sms);
  // Only bank senders reach an event insert, so the code is never null there.
  final senderCode = parser.eventSenderCode(sms.sender);
  Future<int?> insertNew({
    required String kind,
    String? reason,
    ParserStamp? stamp,
    TransactionFacts? facts,
  }) => _insertNewEvent(
    db,
    fingerprintKey,
    senderCode!,
    sms,
    outcome: kind,
    reason: reason,
    stamp: stamp,
    facts: facts,
  );

  return db.transaction(() async {
    switch (resolved) {
      case NonFinancial(:final kind):
        await db.countNonFinancial(kind.name);
        return IngestResult.nonFinancial;
      case Parsed(:final facts, :final stamp):
        final eventId = await insertNew(
          kind: 'parsed',
          stamp: stamp,
          facts: facts,
        );
        if (eventId == null) return IngestResult.duplicate;
        await _recordTransaction(db, eventId, facts);
        return IngestResult.parsed;
      case Rejected(:final reason, :final stamp):
        final eventId = await insertNew(
          kind: 'rejected',
          reason: reason.name,
          stamp: stamp,
        );
        return eventId == null ? IngestResult.duplicate : IngestResult.rejected;
      case Unknown(:final reason):
        final eventId = await insertNew(kind: 'unknown', reason: reason.name);
        return eventId == null ? IngestResult.duplicate : IngestResult.unknown;
    }
  });
}

/// Inserts the event row, or returns null if the message is a duplicate.
Future<int?> _insertNewEvent(
  FincyDatabase db,
  List<int> fingerprintKey,
  String senderCode,
  IncomingSms sms, {
  required String outcome,
  String? reason,
  ParserStamp? stamp,
  TransactionFacts? facts,
}) async {
  final fingerprint = fingerprintOf(fingerprintKey, senderCode, sms.body);
  final duplicate = await db.isDuplicate(
    inboxId: sms.inboxId,
    fingerprint: fingerprint,
    receivedAt: sms.receivedAt,
    window: _duplicateWindow,
  );
  if (duplicate) return null;
  return db
      .into(db.sourceEvents)
      .insert(
        SourceEventsCompanion.insert(
          sender: sms.sender,
          inboxId: Value(sms.inboxId),
          fingerprint: fingerprint,
          receivedAt: sms.receivedAt,
          outcome: outcome,
          reason: Value(reason),
          bundleVersion: Value(stamp?.bundleVersion),
          templateId: Value(stamp?.templateId),
          templateRev: Value(stamp?.templateRev),
          amountPaise: Value(facts?.amount.value),
          direction: Value(facts?.direction.name),
          occurredAt: Value(facts?.occurredAt),
          bank: Value(facts?.bank),
          accountLast4: Value(facts?.accountLast4),
          counterparty: Value(facts?.counterparty?.value),
          upiId: Value(facts?.upiId?.value),
          reference: Value(facts?.reference),
          method: Value(facts?.method.name),
        ),
      );
}

Future<void> _recordTransaction(
  FincyDatabase db,
  int eventId,
  TransactionFacts facts,
) async {
  final reference = facts.reference;
  final candidates = reference == null
      ? <TxnCandidate>[]
      : [
          for (final row in await db.transactionsWithReference(reference))
            TxnCandidate(
              id: row.id,
              amount: Paise(row.amountPaise),
              direction: Direction.values.byName(row.direction),
            ),
        ];
  final decision = reconcile(facts, candidates);
  final txnId = switch (decision) {
    LinkTo(:final txnId) => txnId,
    CreateNew() =>
      await db
          .into(db.transactions)
          .insert(
            TransactionsCompanion.insert(
              amountPaise: facts.amount.value,
              direction: facts.direction.name,
              ledgerClass: ledgerClassOf(facts.direction).name,
              occurredAt: facts.occurredAt,
              bank: facts.bank,
              accountLast4: Value(facts.accountLast4),
              counterparty: Value(facts.counterparty?.value),
              upiId: Value(facts.upiId?.value),
              reference: Value(facts.reference),
              method: facts.method.name,
            ),
          ),
  };
  await db
      .into(db.txnEvents)
      .insert(TxnEventsCompanion.insert(txnId: txnId, eventId: eventId));
}
