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
///
/// With [rescan] set (the pass after a bundle update) the message was seen
/// before: a non-financial one is not counted again, and a duplicate whose
/// stored event is an `unknown` or `rejected` skeleton is upgraded in place
/// when the new bundle parses it. Existing transaction ids never change.
// ponytail: no dead-letter handling; a throw aborts this message's writes and
// propagates. Add a failed-events table and retry if that proves too blunt.
Future<IngestResult> ingestOne(
  FincyDatabase db,
  Parser parser,
  List<int> fingerprintKey,
  IncomingSms sms, {
  ParseOutcome? outcome,
  bool rescan = false,
}) {
  final resolved = outcome ?? parser.parse(sms);
  // Only bank senders reach an event insert, so the code is never null there.
  final senderCode = parser.eventSenderCode(sms.sender);
  // A sender the bank list does not know: its money-like text is read, but
  // stays in review until the user confirms it.
  final unlisted = parser.senderCode(sms.sender) == null;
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
    // A money-like message (it has a verb and an account mask, or it would not
    // be read) from an unlisted sender: counted on a rescan too, since that is
    // the first time an upgraded phone sees such senders. Counted per distinct
    // code, so a repeat adds nothing.
    if (unlisted &&
        senderCode != null &&
        (resolved is Parsed || resolved is Unknown)) {
      await db.countUnreadSender(senderCode);
    }
    switch (resolved) {
      case NonFinancial() when rescan:
        return IngestResult.nonFinancial;
      case NonFinancial(:final kind):
        await db.countNonFinancial(kind.name);
        return IngestResult.nonFinancial;
      case Parsed(:final facts, :final stamp, :final companion):
        var eventId = await insertNew(
          kind: 'parsed',
          stamp: stamp,
          facts: facts,
        );
        if (eventId == null && rescan) {
          eventId = await _upgradeSkeleton(
            db,
            fingerprintKey,
            senderCode!,
            sms,
            stamp,
            facts,
          );
        }
        if (eventId == null) return IngestResult.duplicate;
        await _recordTransaction(
          db,
          parser,
          eventId,
          facts,
          companion,
          unlisted: unlisted,
        );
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

/// The columns that say what the parser made of a message.
SourceEventsCompanion _outcomeColumns(
  String outcome,
  String? reason,
  ParserStamp? stamp,
  TransactionFacts? facts,
) => SourceEventsCompanion(
  outcome: Value(outcome),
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
);

Future<SourceEvent?> _duplicateOf(
  FincyDatabase db,
  String fingerprint,
  IncomingSms sms,
) => db.duplicateOf(
  inboxId: sms.inboxId,
  fingerprint: fingerprint,
  receivedAt: sms.receivedAt,
  window: _duplicateWindow,
);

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
  if (await _duplicateOf(db, fingerprint, sms) != null) return null;
  return db
      .into(db.sourceEvents)
      .insert(
        _outcomeColumns(outcome, reason, stamp, facts).copyWith(
          sender: Value(sms.sender),
          inboxId: Value(sms.inboxId),
          fingerprint: Value(fingerprint),
          receivedAt: Value(sms.receivedAt),
        ),
      );
}

/// Turns the stored `unknown` or `rejected` event of [sms] into a parsed one
/// and returns its id; null if the message has no such event.
Future<int?> _upgradeSkeleton(
  FincyDatabase db,
  List<int> fingerprintKey,
  String senderCode,
  IncomingSms sms,
  ParserStamp stamp,
  TransactionFacts facts,
) async {
  final fingerprint = fingerprintOf(fingerprintKey, senderCode, sms.body);
  final old = await _duplicateOf(db, fingerprint, sms);
  if (old == null || (old.outcome != 'unknown' && old.outcome != 'rejected')) {
    return null;
  }
  await (db.update(db.sourceEvents)..where((e) => e.id.equals(old.id))).write(
    _outcomeColumns('parsed', null, stamp, facts),
  );
  return old.id;
}

Future<void> _recordTransaction(
  FincyDatabase db,
  Parser parser,
  int eventId,
  TransactionFacts facts,
  bool companion, {
  required bool unlisted,
}) async {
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
  if (linked != null && !unlisted) await _promoteReview(db, linked, facts);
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
              ledgerClass: unlisted
                  ? LedgerClass.needsReview.name
                  : ledgerClassOf(facts.direction).name,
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

/// A bank's own message for a payment an unlisted sender's message created
/// first: the payment now counts, as the bank's direction says.
Future<void> _promoteReview(
  FincyDatabase db,
  int txnId,
  TransactionFacts facts,
) =>
    (db.update(db.transactions)..where(
          (t) => t.id.equals(txnId) & t.ledgerClass.equals('needsReview'),
        ))
        .write(
          TransactionsCompanion(
            ledgerClass: Value(ledgerClassOf(facts.direction).name),
          ),
        );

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

/// Copies what the detailed SMS knows onto the row a companion created: the
/// payee, reference, account, method and the payment's own time (the companion
/// only has the time it arrived).
Future<void> _fillFrom(FincyDatabase db, TxnRow row, TransactionFacts facts) {
  final held = row.accountLast4;
  final incoming = facts.accountLast4;
  final longer =
      held == null || (incoming != null && incoming.length > held.length)
      ? incoming
      : held;
  return (db.update(db.transactions)..where((t) => t.id.equals(row.id))).write(
    TransactionsCompanion(
      occurredAt: Value(facts.occurredAt),
      counterparty: Value(facts.counterparty?.value ?? row.counterparty),
      upiId: Value(facts.upiId?.value ?? row.upiId),
      reference: Value(facts.reference ?? row.reference),
      accountLast4: Value(longer),
      method: Value(facts.method.name),
    ),
  );
}
