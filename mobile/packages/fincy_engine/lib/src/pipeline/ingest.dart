import 'package:drift/drift.dart';

import '../domain/accounts.dart';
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
        final rawCode = parser.eventSenderCode(sms.sender);
        if (kind == NonFinancialKind.notBankSender &&
            rawCode != null &&
            parser.hasTransactionVerb(sms.body.reveal())) {
          await db.countUnreadSender(rawCode);
        }
        return IngestResult.nonFinancial;
      case Parsed(:final facts, :final stamp, :final companion):
        final eventId = await insertNew(
          kind: 'parsed',
          stamp: stamp,
          facts: facts,
        );
        if (eventId == null) return IngestResult.duplicate;
        await _recordTransaction(db, parser, eventId, facts, companion);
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
  Parser parser,
  int eventId,
  TransactionFacts facts,
  bool companion,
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
  final linked = decision is LinkTo ? decision.txnId : null;
  // A reference link is exact. Otherwise a companion SMS and its detailed SMS
  // are the same payment (#6.2a), whichever arrived first.
  final merged = linked != null && !companion
      ? null
      : await _mergePartner(db, parser, facts, companion);
  if (merged != null && !companion) await _fillFrom(db, merged, facts);
  final txnId =
      linked ??
      merged?.id ??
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
          );
  await db
      .into(db.txnEvents)
      .insert(TxnEventsCompanion.insert(txnId: txnId, eventId: eventId));
}

/// The nearest transaction that holds the other half of a companion pair: for
/// a companion SMS one with a detailed event and no companion yet, for a
/// detailed SMS one with a companion and no detailed event yet. Two detailed
/// SMS, or two companions, are never merged.
Future<TxnRow?> _mergePartner(
  FincyDatabase db,
  Parser parser,
  TransactionFacts facts,
  bool companion,
) async {
  final near = await db.transactionsNear(
    bank: facts.bank,
    amountPaise: facts.amount.value,
    direction: facts.direction.name,
    at: facts.occurredAt,
    window: companionWindow,
  );
  int gap(TxnRow r) =>
      r.occurredAt.difference(facts.occurredAt).inSeconds.abs();
  near.sort((a, b) => gap(a).compareTo(gap(b)));
  for (final row in near) {
    if (!sameAccount(row.accountLast4, facts.accountLast4)) continue;
    final ids = await db.templateIdsOf(row.id);
    final hasCompanion = ids.any(
      (id) => id != null && parser.isCompanionTemplate(id),
    );
    final hasDetailed = ids.any(
      (id) => id != null && !parser.isCompanionTemplate(id),
    );
    if (companion
        ? hasDetailed && !hasCompanion
        : hasCompanion && !hasDetailed) {
      return row;
    }
  }
  return null;
}

/// Copies what the detailed SMS knows onto the row a companion created.
Future<void> _fillFrom(FincyDatabase db, TxnRow row, TransactionFacts facts) {
  final held = row.accountLast4;
  final incoming = facts.accountLast4;
  final longer =
      held == null || (incoming != null && incoming.length > held.length)
      ? incoming
      : held;
  return (db.update(db.transactions)..where((t) => t.id.equals(row.id))).write(
    TransactionsCompanion(
      counterparty: Value(facts.counterparty?.value ?? row.counterparty),
      upiId: Value(facts.upiId?.value ?? row.upiId),
      reference: Value(facts.reference ?? row.reference),
      accountLast4: Value(longer),
      method: Value(facts.method.name),
    ),
  );
}
