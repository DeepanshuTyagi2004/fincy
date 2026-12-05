import 'package:drift/drift.dart';

import '../domain/money.dart';
import '../ingest/event_identity.dart';
import '../ingest/incoming_sms.dart';
import '../domain/transaction.dart';
import '../parse/outcome.dart';
import '../parse/parser.dart';
import '../reconcile/reconciler.dart';
import '../store/database.dart';

enum IngestResult { parsed, duplicate, nonFinancial, rejected, unknown }

// ponytail: 120 s covers the same SMS delivered twice; widen or use the inbox
// id alone if devices redeliver later.
const Duration _duplicateWindow = Duration(seconds: 120);

/// Parses one message and writes its rows, all in one database transaction.
// ponytail: no dead-letter handling; a throw aborts this message's writes and
// propagates. Add a failed-events table and retry if that proves too blunt.
Future<IngestResult> ingestOne(
  FincyDatabase db,
  Parser parser,
  List<int> fingerprintKey,
  IncomingSms sms,
) {
  final outcome = parser.parse(sms);
  return db.transaction(() async {
    if (outcome is NonFinancial) {
      await db.countNonFinancial(outcome.kind.name);
      return IngestResult.nonFinancial;
    }
    final fingerprint = fingerprintOf(fingerprintKey, sms.sender, sms.body);
    final duplicate = await db.isDuplicate(
      inboxId: sms.inboxId,
      fingerprint: fingerprint,
      receivedAt: sms.receivedAt,
      window: _duplicateWindow,
    );
    if (duplicate) return IngestResult.duplicate;

    final eventId = await db
        .into(db.sourceEvents)
        .insert(_eventRow(sms, fingerprint, outcome));
    if (outcome is Parsed) {
      await _recordTransaction(db, eventId, outcome.facts);
      return IngestResult.parsed;
    }
    return outcome is Rejected ? IngestResult.rejected : IngestResult.unknown;
  });
}

SourceEventsCompanion _eventRow(
  IncomingSms sms,
  String fingerprint,
  ParseOutcome outcome,
) {
  final base = SourceEventsCompanion.insert(
    sender: sms.sender,
    inboxId: Value(sms.inboxId),
    fingerprint: fingerprint,
    receivedAt: sms.receivedAt,
    outcome: switch (outcome) {
      Parsed() => 'parsed',
      Rejected() => 'rejected',
      _ => 'unknown',
    },
  );
  return switch (outcome) {
    Parsed(:final facts, :final stamp) => base.copyWith(
      bundleVersion: Value(stamp.bundleVersion),
      templateId: Value(stamp.templateId),
      templateRev: Value(stamp.templateRev),
      amountPaise: Value(facts.amount.value),
      direction: Value(facts.direction.name),
      occurredAt: Value(facts.occurredAt),
      bank: Value(facts.bank),
      accountLast4: Value(facts.accountLast4),
      counterparty: Value(facts.counterparty?.value),
      upiId: Value(facts.upiId?.value),
      reference: Value(facts.reference),
      method: Value(facts.method.name),
    ),
    Rejected(:final reason, :final stamp) => base.copyWith(
      reason: Value(reason.name),
      bundleVersion: Value(stamp.bundleVersion),
      templateId: Value(stamp.templateId),
      templateRev: Value(stamp.templateRev),
    ),
    Unknown(:final reason) => base.copyWith(reason: Value(reason.name)),
    // Handled before any event is written; kept for an exhaustive switch.
    NonFinancial() => base, // coverage:ignore-line
  };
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
