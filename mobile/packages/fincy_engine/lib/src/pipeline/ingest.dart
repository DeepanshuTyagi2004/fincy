import 'package:drift/drift.dart';

import '../domain/accounts.dart';
import '../domain/money.dart';
import '../domain/transaction.dart';
import '../engine.dart' show manualBank;
import '../ingest/channel.dart';
import '../ingest/event_identity.dart';
import '../ingest/incoming_email.dart';
import '../ingest/incoming_notification.dart';
import '../ingest/incoming_sms.dart';
import '../privacy/raw_text.dart';
import '../parse/generic.dart'
    show
        debitCardTemplateIds,
        isCashTemplateId,
        genericConfirmationTemplateId,
        genericCountsAlone,
        hasTransactionAmount,
        isGenericTemplateId;
import '../parse/outcome.dart';
import '../parse/parser.dart';
import '../reconcile/cross_channel.dart';
import '../reconcile/payee.dart';
import '../reconcile/reconciler.dart';
import '../store/database.dart';
import 'cash_parts.dart';
import 'classify_all.dart' show decisionLooksRight;
import 'same_payment.dart';

/// How [parser] judges bank names: a bank is one not typed in and not a
/// payment app's name.
Banks banksOf(Parser parser) => (
  isBank: (bank) => bank != manualBank && !parser.isUnknownBank(bank),
  sameBank: parser.sameBank,
);

enum IngestResult { parsed, duplicate, nonFinancial, rejected, unknown }

/// True when [result] inserted or updated a transaction or event row, so the
/// classification may be stale. A duplicate and a non-financial message write
/// no such row.
bool ingestWroteRows(IngestResult result) =>
    result != IngestResult.duplicate && result != IngestResult.nonFinancial;

/// What an ingest did and which transaction it wrote or updated (null when
/// it wrote none: a duplicate, a non-financial, rejected or unknown message).
typedef Ingested = ({IngestResult result, int? txnId});

Ingested _noRow(IngestResult result) => (result: result, txnId: null);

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
/// A rescan of many messages passes [typed], read once with [typedEntries].
// ponytail: no dead-letter handling; a throw aborts this message's writes and
// propagates. Add a failed-events table and retry if that proves too blunt.
Future<Ingested> ingestOne(
  FincyDatabase db,
  Parser parser,
  PayeeBook payees,
  List<int> fingerprintKey,
  IncomingSms sms, {
  ParseOutcome? outcome,
  bool rescan = false,
  List<TxnRow>? typed,
}) {
  // Only bank senders reach an event insert, so the code is never null there.
  final senderCode = parser.eventSenderCode(sms.sender);
  final rawCode = parser.rawSenderCode(sms.sender);
  return _ingest(
    db,
    parser,
    payees,
    fingerprintKey,
    _Source(
      channel: Channel.sms,
      sender: sms.sender,
      code: senderCode,
      // Listing a bank can change the code ("SIBSMSS" to "SIBSMS"): a message
      // stored under the old one is still the same message.
      rawFingerprint: rawCode == null || rawCode == senderCode
          ? null
          : fingerprintOf(fingerprintKey, rawCode, sms.body),
      text: sms.body,
      at: sms.receivedAt,
      inboxId: sms.inboxId,
      // A sender the bank list does not know: its money-like text is read,
      // but stays in review until the user confirms it.
      unlisted: parser.senderCode(sms.sender) == null,
    ),
    outcome ?? parser.parse(sms),
    rescan: rescan,
    typed: typed,
  );
}

/// Parses one email and writes its rows. [userSenders] maps an address the
/// user added to its bank id (null when it has none).
Future<Ingested> ingestEmail(
  FincyDatabase db,
  Parser parser,
  PayeeBook payees,
  List<int> fingerprintKey,
  IncomingEmail email,
  Map<String, String?> userSenders,
  int bundleVersion, {
  bool rescan = false,
}) {
  final address = email.from.trim().toLowerCase();
  final sender = parser.emailSender(address, userSenders);
  return _ingest(
    db,
    parser,
    payees,
    fingerprintKey,
    _Source(
      channel: Channel.email,
      sender: address,
      code: address,
      text: RawText('${email.subject.reveal()}\n${email.body.reveal()}'),
      at: email.receivedAt,
      externalId: email.messageId,
      bundleVersion: bundleVersion,
    ),
    sender == null
        ? const NonFinancial(NonFinancialKind.notBankSender)
        : parser.parseEmail(email, sender),
    rescan: rescan,
  );
}

/// Parses one payment-app notification and writes its rows.
Future<Ingested> ingestNotification(
  FincyDatabase db,
  Parser parser,
  PayeeBook payees,
  List<int> fingerprintKey,
  IncomingNotification n,
) {
  final app = parser.notificationApp(n.packageName);
  return _ingest(
    db,
    parser,
    payees,
    fingerprintKey,
    _Source(
      channel: Channel.notification,
      sender: n.packageName,
      code: n.packageName,
      text: RawText('${n.title.reveal()}\n${n.text.reveal()}'),
      at: n.postedAt,
      // Apps reuse a key for different payments: the post time tells them apart.
      externalId: '${n.key}|${n.postedAt.millisecondsSinceEpoch}',
    ),
    app == null
        ? const NonFinancial(NonFinancialKind.notBankSender)
        : parser.parseNotification(n, app),
  );
}

/// What the write path needs to know about one message, whatever its channel.
final class _Source {
  const _Source({
    required this.channel,
    required this.sender,
    required this.code,
    required this.text,
    required this.at,
    this.inboxId,
    this.externalId,
    this.rawFingerprint,
    this.unlisted = false,
    this.bundleVersion = 0,
  });

  final Channel channel;

  /// The raw sender (SMS header, email address, package name).
  final String sender;

  /// What the fingerprint is keyed on; null for an SMS no event is made of.
  final String? code;

  /// All the message text, for the fingerprint only.
  final RawText text;
  final DateTime at;
  final int? inboxId;
  final String? externalId;
  final String? rawFingerprint;
  final bool unlisted;

  /// The bundle that read an email, kept with its seen id.
  final int bundleVersion;
}

Future<Ingested> _ingest(
  FincyDatabase db,
  Parser parser,
  PayeeBook payees,
  List<int> fingerprintKey,
  _Source source,
  ParseOutcome resolved, {
  bool rescan = false,
  List<TxnRow>? typed,
}) {
  final senderCode = source.code;
  final unlisted = source.unlisted;
  Future<int?> insertNew({
    required String kind,
    String? reason,
    ParserStamp? stamp,
    TransactionFacts? facts,
  }) => _insertNewEvent(
    db,
    fingerprintKey,
    source,
    outcome: kind,
    reason: reason,
    stamp: stamp,
    facts: facts,
  );

  // An email read as no payment, unknown or rejected: its id is kept with
  // this bundle version, so only a newer bundle fetches it again.
  Future<void> markEmailRead() async {
    final messageId = source.externalId;
    if (source.channel == Channel.email && messageId != null) {
      await db.markEmailSeen(messageId, source.bundleVersion);
    }
  }

  return db.transaction(() async {
    // The rescan is about to make again a payment that counted.
    final recounted =
        rescan && await _retractMisread(db, fingerprintKey, source, resolved);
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
        return _noRow(IngestResult.nonFinancial);
      case NonFinancial(:final kind):
        await db.countNonFinancial(kind.name);
        await markEmailRead();
        return _noRow(IngestResult.nonFinancial);
      case Parsed(
        :final facts,
        :final stamp,
        :final companion,
        :final doubted,
        :final unclear,
      ):
        var eventId = await insertNew(
          kind: 'parsed',
          reason: unclear ? unclearReason : null,
          stamp: stamp,
          facts: facts,
        );
        // An email an older bundle could not read is upgraded in place.
        if (eventId == null && (rescan || source.channel == Channel.email)) {
          eventId = await _upgradeSkeleton(
            db,
            fingerprintKey,
            source,
            stamp,
            facts,
            reason: unclear ? unclearReason : null,
          );
        }
        if (eventId == null) {
          // An already-read message has no new row, but a rescan may now see
          // what its wording says (the credit hint of a row read before it).
          if (rescan) {
            await _fillHintOfDuplicate(db, fingerprintKey, source, facts);
            await _fillBalanceOfDuplicate(db, fingerprintKey, source, facts);
            await _fillReferenceOfDuplicate(db, fingerprintKey, source, facts);
            await _refreshGuess(
              db,
              parser,
              fingerprintKey,
              source,
              facts,
              stamp,
              typed,
              doubted: doubted,
              unclear: unclear,
            );
          }
          return _noRow(IngestResult.duplicate);
        }
        final txnId = await recordTransaction(
          db,
          parser,
          payees,
          eventId,
          facts,
          companion,
          channel: source.channel,
          unlisted: unlisted,
          templateId: stamp.templateId,
          doubted: doubted,
          unclear: unclear,
          app: source.channel == Channel.notification ? source.sender : null,
        );
        if (recounted && !doubted && !unclear) {
          await _promoteReview(db, txnId, facts.direction);
        } else if (rescan) {
          await _holdBesideTyped(db, txnId, typed ?? await typedEntries(db));
        }
        return (result: IngestResult.parsed, txnId: txnId);
      case Rejected(:final reason, :final stamp):
        final eventId = await insertNew(
          kind: 'rejected',
          reason: reason.name,
          stamp: stamp,
        );
        await markEmailRead();
        return _noRow(
          eventId == null ? IngestResult.duplicate : IngestResult.rejected,
        );
      case Unknown(:final reason):
        final eventId = await insertNew(kind: 'unknown', reason: reason.name);
        await markEmailRead();
        return _noRow(
          eventId == null ? IngestResult.duplicate : IngestResult.unknown,
        );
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
  balancePaise: Value(facts?.balance?.value),
);

Future<SourceEvent?> _duplicateOf(
  FincyDatabase db,
  String fingerprint,
  _Source source,
) async {
  final external = source.externalId;
  if (external != null) {
    final same = await db.eventByExternalId(source.channel.name, external);
    if (same != null) return same;
  }
  var found = await db.duplicateOf(
    inboxId: source.inboxId,
    fingerprint: fingerprint,
    receivedAt: source.at,
    window: _duplicateWindow,
  );
  final raw = source.rawFingerprint;
  if (found == null && raw != null) {
    found = await db.duplicateOf(
      inboxId: source.inboxId,
      fingerprint: raw,
      receivedAt: source.at,
      window: _duplicateWindow,
    );
  }
  // Heal: the SMS now sits in this inbox row, whatever the stored event kept.
  final id = source.inboxId;
  if (found != null &&
      id != null &&
      found.channel == Channel.sms.name &&
      found.inboxId != id) {
    await db.healInboxId(found.id, id);
  }
  return found;
}

/// Inserts the event row, or returns null if the message is a duplicate.
Future<int?> _insertNewEvent(
  FincyDatabase db,
  List<int> fingerprintKey,
  _Source source, {
  required String outcome,
  String? reason,
  ParserStamp? stamp,
  TransactionFacts? facts,
}) async {
  final fingerprint = fingerprintOf(fingerprintKey, source.code!, source.text);
  if (await _duplicateOf(db, fingerprint, source) != null) return null;
  return db
      .into(db.sourceEvents)
      .insert(
        _outcomeColumns(outcome, reason, stamp, facts).copyWith(
          sender: Value(source.sender),
          inboxId: Value(source.inboxId),
          fingerprint: Value(fingerprint),
          receivedAt: Value(source.at),
          channel: Value(source.channel.name),
          externalId: Value(source.externalId),
        ),
      );
}

/// Sets the credit hint of row [txnId] from [facts] when the row has none.
/// Every path that adds a message to a row calls it, so a merge never loses a
/// hint the first message did not have.
Future<void> fillCreditHint(
  FincyDatabase db,
  int txnId,
  TransactionFacts facts,
) async {
  final hint = facts.creditHint;
  if (hint == null) return;
  await (db.update(db.transactions)
        ..where((t) => t.id.equals(txnId) & t.creditHint.isNull()))
      .write(TransactionsCompanion(creditHint: Value(hint.name)));
}

/// A rescan reads a message again; if its event already made a payment, that
/// payment gets the hint the message now gives.
Future<void> _fillHintOfDuplicate(
  FincyDatabase db,
  List<int> fingerprintKey,
  _Source source,
  TransactionFacts facts,
) async {
  if (facts.creditHint == null) return;
  final fingerprint = fingerprintOf(fingerprintKey, source.code!, source.text);
  final event = await _duplicateOf(db, fingerprint, source);
  if (event == null) return;
  final links = await (db.select(
    db.txnEvents,
  )..where((l) => l.eventId.equals(event.id))).get();
  for (final l in links) {
    await fillCreditHint(db, l.txnId, facts);
  }
}

/// A rescan reads a message again; if its event stored no balance, it gets the
/// one the message quotes.
Future<void> _fillBalanceOfDuplicate(
  FincyDatabase db,
  List<int> fingerprintKey,
  _Source source,
  TransactionFacts facts,
) async {
  final balance = facts.balance;
  if (balance == null) return;
  final fingerprint = fingerprintOf(fingerprintKey, source.code!, source.text);
  final event = await _duplicateOf(db, fingerprint, source);
  if (event == null) return;
  await (db.update(db.sourceEvents)
        ..where((e) => e.id.equals(event.id) & e.balancePaise.isNull()))
      .write(SourceEventsCompanion(balancePaise: Value(balance.value)));
}

/// A rescan reads a message again; if its event stored no reference (a fake
/// one was cleared, see `repairFakeReferences`), the event and its payment get
/// the one the message gives. Only a payment the user touched comes here (see
/// [_retractMisread]): another message of it that already has its own untouched
/// row joins it.
Future<void> _fillReferenceOfDuplicate(
  FincyDatabase db,
  List<int> fingerprintKey,
  _Source source,
  TransactionFacts facts,
) async {
  final reference = facts.reference;
  if (reference == null) return;
  final fingerprint = fingerprintOf(fingerprintKey, source.code!, source.text);
  final event = await _duplicateOf(db, fingerprint, source);
  if (event == null || event.reference != null) return;
  final twins = await _sameReference(db, reference);
  await (db.update(db.sourceEvents)..where((e) => e.id.equals(event.id))).write(
    SourceEventsCompanion(reference: Value(reference)),
  );
  final link = await (db.select(
    db.txnEvents,
  )..where((l) => l.eventId.equals(event.id))).getSingleOrNull();
  if (link == null) return;
  await (db.update(db.transactions)
        ..where((t) => t.id.equals(link.txnId) & t.reference.isNull()))
      .write(TransactionsCompanion(reference: Value(reference)));
  final twin = reconcile(facts, [
    for (final t in twins)
      if (t.id != link.txnId) t,
  ]);
  if (twin is LinkTo) await db.joinIfUntouched(twin.txnId, into: link.txnId);
}

/// A rescan reads a guess again with a newer bundle: the row gets the bank,
/// direction, account and payee the message gives now. Only a payment of this
/// one message that the user has not touched; its id stays.
Future<void> _refreshGuess(
  FincyDatabase db,
  Parser parser,
  List<int> fingerprintKey,
  _Source source,
  TransactionFacts facts,
  ParserStamp stamp,
  List<TxnRow>? typed, {
  required bool doubted,
  required bool unclear,
}) async {
  final fingerprint = fingerprintOf(fingerprintKey, source.code!, source.text);
  final event = await _duplicateOf(db, fingerprint, source);
  if (event == null || !isGenericTemplateId(event.templateId)) return;
  // A reading that says less never takes back a payee, a reference or the
  // cash mark that is stored.
  final counterparty = facts.counterparty?.value ?? event.counterparty;
  final upiId = facts.upiId?.value ?? event.upiId;
  final templateId =
      isCashTemplateId(event.templateId) && !isCashTemplateId(stamp.templateId)
      ? event.templateId!
      : stamp.templateId;
  if (event.direction == facts.direction.name &&
      event.bank == facts.bank &&
      event.accountLast4 == facts.accountLast4 &&
      event.counterparty == counterparty &&
      event.upiId == upiId &&
      // The same facts may now count otherwise: cash needs no payee.
      _countingOf(event.templateId) == _countingOf(templateId)) {
    return;
  }
  final link = await (db.select(
    db.txnEvents,
  )..where((l) => l.eventId.equals(event.id))).getSingleOrNull();
  if (link == null || !await db.isUntouchedSingle(link.txnId)) return;
  final row = (await db.transactionById(link.txnId));
  // Money never turns round by itself: a debit read as a credit, or the other
  // way, waits for the user, and the row is left as it was.
  if (row.direction != Direction.unknown.name &&
      row.direction != facts.direction.name) {
    await _hold(db, row.id);
    return;
  }
  // Another row of this amount may be the same payment (an email or a
  // statement beside an SMS from a bank then unknown): counting this one too
  // would double it. Two references that differ are two payments.
  final near = await db.transactionsNearAnyBank(
    amountPaise: facts.amount.value,
    direction: facts.direction.name,
    at: facts.occurredAt,
    window: widestWindow,
  );
  final onDay = await db.statementTransactionsNear(
    amountPaise: facts.amount.value,
    direction: facts.direction.name,
    at: facts.occurredAt,
    window: statementWindow,
  );
  final reference = facts.reference;
  final own = CrossCandidate.ofMessage(
    facts,
    source.channel,
    debitCard: debitCardTemplateIds.contains(templateId),
    cash: isCashTemplateId(templateId),
  );
  final kinds = await db.eventKindsOf({
    for (final t in [...near, ...onDay]) t.id,
  });
  final readings = await _readingsOf(
    db,
    parser,
    await sameCopies(db),
    [...near, ...onDay],
    at: facts.occurredAt,
    kinds: kinds,
  );
  List<_Shown> shown(List<TxnRow> rows) => [
    for (final t in rows)
      ...readings[t.id] ?? [(row: t, kinds: _kindsOf(kinds, t), sms: const [])],
  ];
  // Only a row that could be this payment, as ingest would judge it.
  bool fits(_Shown s) {
    final t = s.row;
    return t.id != row.id &&
        (t.reference == null ||
            reference == null ||
            t.reference == reference) &&
        (t.bank == facts.bank ||
            s.kinds.open ||
            parser.isUnknownBank(t.bank) ||
            parser.isUnknownBank(facts.bank) ||
            parser.sameBank(t.bank, facts.bank));
  }

  final timed = shown(near).where(fits).toList();
  final dated = shown(onDay).where(fits).toList();
  final rival =
      [
        ...timed,
        for (final s in dated)
          if (isStatementOnly(s.kinds.channels)) s,
      ].any((s) {
        final events = s.kinds;
        final other = _candidateOf(s.row, events);
        if (!events.channels.contains(source.channel)) {
          return mayBeOnePayment(own, other);
        }
        // As in a fresh import, a row its own channel told of is another payment,
        // but for two kinds of SMS about one.
        return source.channel == Channel.sms &&
            mayBeOneSms(
              own,
              other,
              sameKind: events.templateIds
                  .map((id) => _smsKindOf(parser, id))
                  .contains(_smsKindOf(parser, stamp.templateId)),
            );
      });
  var held =
      doubted ||
      unclear ||
      rival ||
      await _toldByAnotherCode(db, parser, source, facts, [
        for (final s in timed)
          if (s.kinds.templateIds.every(isGenericTemplateId)) s.row,
      ]) ||
      _isUnsure(
        facts,
        source.channel,
        unlisted: source.unlisted,
        templateId: templateId,
      );
  // The row may have had no direction before this reading.
  final reread = row.copyWith(direction: facts.direction.name);
  final asTyped =
      !held &&
      !_counted(row, event.templateId, source.channel) &&
      await _takesTypedEntry(db, reread, typed ?? await typedEntries(db));
  held = held || asTyped;
  await (db.update(db.sourceEvents)..where((e) => e.id.equals(event.id))).write(
    _outcomeColumns(
      'parsed',
      unclear ? unclearReason : null,
      ParserStamp(stamp.bundleVersion, templateId, stamp.templateRev),
      facts,
    ).copyWith(
      counterparty: Value(counterparty),
      upiId: Value(upiId),
      reference: Value(facts.reference ?? event.reference),
    ),
  );
  await (db.update(db.transactions)..where((t) => t.id.equals(row.id))).write(
    TransactionsCompanion(
      direction: Value(facts.direction.name),
      // A row that counted stays counted, even when this reading alone would
      // be held: an update never takes back a payment for that (#219).
      ledgerClass: Value(
        asTyped ||
                held && row.ledgerClass != ledgerClassOf(facts.direction).name
            ? LedgerClass.needsReview.name
            : ledgerClassOf(facts.direction).name,
      ),
      bank: Value(facts.bank),
      accountLast4: Value(facts.accountLast4),
      counterparty: Value(counterparty),
      upiId: Value(upiId),
      method: Value(facts.method.name),
    ),
  );
}

/// The cursor on a typed entry, naming the payment a rescan held because the
/// entry is it. No decision of the user's, so nothing treats it as one; row
/// ids are never reused, so one left behind stands for nothing.
String _holdOf(int typedId) => 'typed_hold:$typedId';

/// The entries the user typed: no message made them. A split's cash part is
/// not one, nor is a copy: its messages are on the payment it is linked to.
Future<List<TxnRow>> typedEntries(FincyDatabase db) async {
  final rows =
      await (db.select(db.transactions)..where(
            (t) => notExistsQuery(
              db.select(db.txnEvents)..where((l) => l.txnId.equalsExp(t.id)),
            ),
          ))
          .get();
  if (rows.isEmpty) return const [];
  final cash = await cashParts(db);
  final copies = await sameCopies(db);
  return [
    for (final r in rows)
      if (!cash.containsKey(r.id) && !copies.containsKey(r.id)) r,
  ];
}

/// A payment only a rescan found may already be in the ledger as the user
/// typed it: then it waits for the user.
Future<void> _holdBesideTyped(
  FincyDatabase db,
  int txnId,
  List<TxnRow> typed,
) async {
  if (typed.isEmpty) return;
  final row = await db.transactionById(txnId);
  if (row.ledgerClass == LedgerClass.needsReview.name ||
      !await db.isUntouchedSingle(txnId)) {
    return;
  }
  if (await _takesTypedEntry(db, row, typed)) await _hold(db, txnId);
}

/// Whether a hand-added entry of the same amount and direction, within a day,
/// stands for [row]. One entry stands for one payment, for good.
Future<bool> _takesTypedEntry(
  FincyDatabase db,
  TxnRow row,
  List<TxnRow> typed,
) async {
  for (final t in typed) {
    if (t.id == row.id ||
        t.amountPaise != row.amountPaise ||
        t.direction != row.direction ||
        t.occurredAt.difference(row.occurredAt).abs() >
            const Duration(days: 1)) {
      continue;
    }
    // A rescan reads the entries once: since, this one may be linked away as
    // a copy, or hold the messages of one.
    if (await (db.select(db.transactions)..where(
              (x) =>
                  x.id.equals(t.id) &
                  notExistsQuery(
                    db.select(db.txnEvents)..where((l) => l.txnId.equals(t.id)),
                  ) &
                  notExistsQuery(
                    db.select(db.userDecisions)..where(
                      (d) =>
                          d.txnId.equals(t.id) &
                          d.kind.equals(decisionSamePayment),
                    ),
                  ),
            ))
            .getSingleOrNull() ==
        null) {
      continue;
    }
    final held = await db.cursor(_holdOf(t.id));
    if (held == row.id) return true;
    if (held != null &&
        await (db.select(
              db.transactions,
            )..where((x) => x.id.equals(held))).getSingleOrNull() !=
            null) {
      continue;
    }
    await db.setCursor(_holdOf(t.id), row.id);
    return true;
  }
  return false;
}

/// Whether a row one generic reading made is in the totals.
bool _counted(TxnRow row, String? templateId, Channel channel) =>
    row.ledgerClass != LedgerClass.needsReview.name &&
    genericCountsAlone(
      direction: Direction.values.byName(row.direction),
      accountLast4: row.accountLast4,
      counterparty: row.counterparty,
      upiId: row.upiId,
      reference: row.reference,
      creditHint: row.creditHint,
      fromPaymentApp: channel == Channel.notification,
      cashWithdrawal: isCashTemplateId(templateId),
    );

/// Whether this SMS and the generic one behind a row of [rows] came from two
/// sender codes of the bank, telling one payment: bundles before version 9
/// held the second. Not so when both quote a reference.
Future<bool> _toldByAnotherCode(
  FincyDatabase db,
  Parser parser,
  _Source source,
  TransactionFacts facts,
  List<TxnRow> rows,
) async {
  if (source.channel != Channel.sms) return false;
  for (final row in rows) {
    if (facts.reference != null && row.reference != null ||
        row.accountLast4 != null && row.accountLast4 != facts.accountLast4 ||
        row.occurredAt.difference(facts.occurredAt).abs() >
            const Duration(minutes: 15)) {
      continue;
    }
    final senders = await (db.select(db.sourceEvents).join([
      innerJoin(
        db.txnEvents,
        db.txnEvents.eventId.equalsExp(db.sourceEvents.id),
      ),
    ])..where(db.txnEvents.txnId.equals(row.id))).get();
    if (senders.any((e) {
      final event = e.readTable(db.sourceEvents);
      return event.channel == Channel.sms.name &&
          parser.eventSenderCode(event.sender) != source.code;
    })) {
      return true;
    }
  }
  return false;
}

enum _SmsKind { generic, companion, detailed }

/// A payment has at most one SMS of each kind.
_SmsKind _smsKindOf(Parser parser, String? templateId) =>
    isGenericTemplateId(templateId)
    ? _SmsKind.generic
    : templateId != null && parser.isCompanionTemplate(templateId)
    ? _SmsKind.companion
    : _SmsKind.detailed;

/// What of a stamp decides whether its row counts.
(bool, bool, bool) _countingOf(String? templateId) => (
  templateId != null && isGenericTemplateId(templateId),
  isCashTemplateId(templateId),
  debitCardTemplateIds.contains(templateId),
);

Future<void> _hold(FincyDatabase db, int txnId) =>
    (db.update(db.transactions)..where((t) => t.id.equals(txnId))).write(
      TransactionsCompanion(ledgerClass: Value(LedgerClass.needsReview.name)),
    );

/// Takes back the payment an older bundle's generic reader made of this
/// message when the current bundle reads it otherwise: a limit or balance
/// taken for a payment, another
/// amount (a credit limit stored as the spend), or a reference where none is
/// stored. The event goes back to `unknown`, so the normal path reads it
/// afresh. A payment another message also describes, or one the user answered
/// about or grouped, stays.
///
/// True when a payment that counted was taken back to be made again with the
/// same amount and direction: it must count again.
Future<bool> _retractMisread(
  FincyDatabase db,
  List<int> fingerprintKey,
  _Source source,
  ParseOutcome resolved,
) async {
  final code = source.code;
  if (code == null) return false;
  final fingerprint = fingerprintOf(fingerprintKey, code, source.text);
  final event = await _duplicateOf(db, fingerprint, source);
  if (event == null || !isGenericTemplateId(event.templateId)) return false;
  final sameAmount =
      resolved is Parsed && resolved.facts.amount.value == event.amountPaise;
  if (sameAmount &&
      (event.reference != null || resolved.facts.reference == null)) {
    return false;
  }
  final link = await (db.select(
    db.txnEvents,
  )..where((l) => l.eventId.equals(event.id))).getSingleOrNull();
  if (link == null || !await db.isUntouchedSingle(link.txnId)) return false;
  // A newer bundle that sees no payment at all may be the one that is wrong:
  // the row is only held for the user. It is deleted when the message quotes
  // nothing but a limit or a balance, which was never a payment's amount.
  if (resolved is! Parsed && hasTransactionAmount(source.text.reveal())) {
    await _hold(db, link.txnId);
    return false;
  }
  // Only the reference is missing: a payment whose alert was shown or answered
  // keeps its row and that mark, and just gets the reference.
  if (sameAmount && await db.hasPrompt(link.txnId)) return false;
  final row = await db.transactionById(link.txnId);
  final again =
      sameAmount &&
      resolved.facts.direction.name == row.direction &&
      _counted(row, event.templateId, source.channel);
  await db.unlinkEvent(event.id);
  await db.deleteTransactions([link.txnId]);
  await (db.update(db.sourceEvents)..where((e) => e.id.equals(event.id))).write(
    _outcomeColumns('unknown', UnknownReason.noTemplate.name, null, null),
  );
  return again;
}

/// The transactions a message with [reference] may belong to.
Future<List<TxnCandidate>> _sameReference(
  FincyDatabase db,
  String reference,
) async => [
  for (final row in await db.transactionsWithReference(reference))
    TxnCandidate(
      id: row.id,
      amount: Paise(row.amountPaise),
      direction: Direction.values.byName(row.direction),
      occurredAt: row.occurredAt,
    ),
];

/// Turns the stored `unknown` or `rejected` event of [source] into a parsed
/// one and returns its id; null if the message has no such event.
Future<int?> _upgradeSkeleton(
  FincyDatabase db,
  List<int> fingerprintKey,
  _Source source,
  ParserStamp stamp,
  TransactionFacts facts, {
  String? reason,
}) async {
  final fingerprint = fingerprintOf(fingerprintKey, source.code!, source.text);
  final old = await _duplicateOf(db, fingerprint, source);
  if (old == null || (old.outcome != 'unknown' && old.outcome != 'rejected')) {
    return null;
  }
  await (db.update(db.sourceEvents)..where((e) => e.id.equals(old.id))).write(
    _outcomeColumns('parsed', reason, stamp, facts),
  );
  return old.id;
}

/// Joins the stored event [eventId] to the transaction [facts] describe, or
/// makes a new one, and returns its id.
Future<int> recordTransaction(
  FincyDatabase db,
  Parser parser,
  PayeeBook payees,
  int eventId,
  TransactionFacts facts,
  bool companion, {
  required Channel channel,
  required bool unlisted,
  required String templateId,
  bool doubted = false,
  bool unclear = false,
  String? app,
}) async {
  final generic = isGenericTemplateId(templateId);
  final reference = facts.reference;
  final candidates = reference == null
      ? <TxnCandidate>[]
      : await _sameReference(db, reference);
  final decision = reconcile(facts, candidates);
  final linked = decision is LinkTo ? decision.txnId : null;
  if (linked != null && !unlisted && !unclear) {
    await _promoteReview(db, linked, facts.direction);
  }
  // A reference link is exact. Otherwise a companion SMS and its detailed SMS
  // are the same payment (#6.2a), whichever arrived first.
  var hold = false;
  // Whether the rules of a link fill the payment the message joins.
  final copies = await sameCopies(db);
  Future<bool> filledAsLinked(int txnId, {bool keepBank = false}) async =>
      copies.containsValue(txnId) &&
      await fillLinked(
        db,
        txnId,
        {
          'bank': keepBank ? null : facts.bank,
          'counterparty': facts.counterparty?.value,
          'upiId': facts.upiId?.value,
          'reference': facts.reference,
          'accountLast4': facts.accountLast4,
          'creditHint': facts.creditHint?.name,
        },
        banksOf(parser),
        sure: facts.accountLast4 != null,
      );
  var merged = channel != Channel.sms || (linked != null && !companion)
      ? null
      : await _mergePartner(db, parser, copies, facts, companion);
  if (merged != null && !companion && !await filledAsLinked(merged.id)) {
    await _fillFrom(db, merged, facts);
  }
  // A generic SMS and a template SMS of one payment (a thank-you next to the
  // bank's own alert) are one row, whichever arrived first.
  if (merged == null &&
      linked == null &&
      channel == Channel.sms &&
      !companion) {
    final found = await _genericTwin(
      db,
      parser,
      copies,
      facts,
      generic: generic,
      confirmation: templateId == genericConfirmationTemplateId,
    );
    merged = found.twin;
    if (merged != null && !generic) {
      // The bank's own alert makes a held generic reading count.
      if (!await filledAsLinked(merged.id)) await _fillFrom(db, merged, facts);
      await _promoteReview(db, merged.id, facts.direction);
    }
    if (found.rivals.isNotEmpty) {
      if (generic) {
        hold = true;
      } else {
        // What the user answered about stays as they left it.
        final open = [
          for (final r in found.rivals)
            if (!await _decided(db, r.id)) r.id,
        ];
        await (db.update(db.transactions)..where((t) => t.id.isIn(open))).write(
          TransactionsCompanion(
            ledgerClass: Value(LedgerClass.needsReview.name),
          ),
        );
      }
    }
  }
  // Without a reference, the same payment seen on another channel (#103).
  var ambiguous = false;
  int? crossed;
  var twins = const <int>[];
  var released = const <int>[];
  var promote = false;
  int? twinOf;
  // A message that counts by itself, and one that also names a listed bank.
  final sure =
      !doubted &&
      !unclear &&
      !_isUnsure(facts, channel, unlisted: unlisted, templateId: templateId);
  final clear = sure && !parser.isUnknownBank(facts.bank);
  if (linked == null && merged == null) {
    switch (await _crossChannelMatch(
      db,
      parser,
      copies,
      payees,
      facts,
      channel,
      app: app,
      clear: clear,
      debitCard: debitCardTemplateIds.contains(templateId),
      cash: isCashTemplateId(templateId),
    )) {
      case final MergeInto into:
        crossed = into.txnId;
        twins = into.twins;
        released = into.released;
        promote = into.promote;
      case TwinOf(:final txnId):
        twinOf = txnId;
      case Ambiguous():
        ambiguous = true;
      case NoMatch(twins: final others):
        twins = others;
    }
  }
  // A template reading on another channel makes a held generic one count, and
  // so does a generic one that counts by itself, for a row held only because
  // nothing that told of it was clear. Such a message also counts a possible
  // twin that turned out to be a payment of its own.
  if (crossed != null &&
      !unlisted &&
      (!generic ||
          sure &&
              (promote && !await _decided(db, crossed) ||
                  await _heldAsUnclear(db, crossed)))) {
    await _promoteReview(db, crossed, facts.direction);
  }
  for (final twin in released) {
    if (!await _decided(db, twin)) {
      await _promoteReview(db, twin, facts.direction);
    }
  }
  final existing = linked ?? crossed;
  final row = existing == null ? null : await db.transactionById(existing);
  // A message Fincy does not trust never renames a counted row's bank. One
  // from a listed bank that only lacks a payee does.
  final keepBank =
      (unlisted || doubted || unclear) &&
      row?.ledgerClass != LedgerClass.needsReview.name;
  if (row != null && !await filledAsLinked(row.id, keepBank: keepBank)) {
    // A row only a statement has seen is on a day, at noon: the message knows
    // when the payment happened.
    final held = _kindsOf(await db.eventKindsOf([row.id]), row);
    final fromStatement = isStatementOnly(held.channels);
    if (fromStatement) {
      await (db.update(db.transactions)..where((t) => t.id.equals(row.id)))
          .write(TransactionsCompanion(occurredAt: Value(facts.occurredAt)));
    }
    if (channel != Channel.sms) {
      // Another channel only fills what the row lacks.
      await _fillMissing(db, parser, row, facts, keepBank: keepBank);
    } else if (!held.channels.contains(Channel.sms)) {
      // The first SMS of a row an email or notification made: SMS facts win,
      // but a companion SMS (no payee, arrival time only) just fills gaps.
      await (companion
          ? _fillMissing(db, parser, row, facts, keepBank: keepBank)
          : _fillFrom(db, row, facts, takeBank: !keepBank));
    }
    // A bank app's alert with no account may have paid from another bank: the
    // message that names the account names the bank.
    if (held.open &&
        !keepBank &&
        facts.accountLast4 != null &&
        !parser.isUnknownBank(facts.bank)) {
      await (db.update(db.transactions)..where((t) => t.id.equals(row.id)))
          .write(TransactionsCompanion(bank: Value(facts.bank)));
    }
    // The statement named the account. A debit card message names the card,
    // and the payment's later messages will too.
    final card = facts.accountLast4;
    if (fromStatement &&
        card != null &&
        debitCardTemplateIds.contains(templateId)) {
      await (db.update(db.transactions)..where((t) => t.id.equals(row.id)))
          .write(TransactionsCompanion(accountLast4: Value(card)));
    }
  }
  final txnId =
      existing ??
      merged?.id ??
      await db
          .into(db.transactions)
          .insert(
            TransactionsCompanion.insert(
              amountPaise: facts.amount.value,
              direction: facts.direction.name,
              // An arrival that fits two payments waits in review too.
              ledgerClass:
                  doubted ||
                      unclear ||
                      hold ||
                      ambiguous ||
                      twinOf != null ||
                      _isUnsure(
                        facts,
                        channel,
                        unlisted: unlisted,
                        templateId: templateId,
                      )
                  ? LedgerClass.needsReview.name
                  : ledgerClassOf(facts.direction).name,
              occurredAt: facts.occurredAt,
              bank: facts.bank,
              accountLast4: Value(facts.accountLast4),
              counterparty: Value(facts.counterparty?.value),
              upiId: Value(facts.upiId?.value),
              reference: Value(facts.reference),
              method: facts.method.name,
              creditHint: Value(facts.creditHint?.name),
            ),
          );
  await db
      .into(db.txnEvents)
      .insert(TxnEventsCompanion.insert(txnId: txnId, eventId: eventId));
  for (final twin in twins) {
    await _holdTwin(db, twin, of: txnId);
  }
  // Whichever path made or found the row, it keeps the first hint it had.
  await fillCreditHint(db, txnId, facts);
  final hint = facts.creditHint;
  if (hint != null) await keepSaidHint(db, txnId, hint.name);
  // Another payment of the same amount fits as well: Fincy cannot tell which
  // this one is, so the new row stays apart and is asked about.
  if (ambiguous) {
    await (db.update(db.sourceEvents)..where((e) => e.id.equals(eventId)))
        .write(const SourceEventsCompanion(reason: Value(ambiguousReason)));
  }
  // Only an alert that would otherwise count is marked a possible twin.
  if (twinOf != null && sure) {
    await (db.update(
      db.sourceEvents,
    )..where((e) => e.id.equals(eventId))).write(
      SourceEventsCompanion(reason: Value('$twinReasonPrefix$twinOf')),
    );
  }
  return txnId;
}

/// Whether a new row for [facts] waits in review (#85, #166).
bool _isUnsure(
  TransactionFacts facts,
  Channel channel, {
  required bool unlisted,
  required String templateId,
}) =>
    unlisted ||
    isGenericTemplateId(templateId) &&
        !genericCountsAlone(
          direction: facts.direction,
          accountLast4: facts.accountLast4,
          counterparty: facts.counterparty?.value,
          upiId: facts.upiId?.value,
          reference: facts.reference,
          creditHint: facts.creditHint?.name,
          fromPaymentApp: channel == Channel.notification,
          cashWithdrawal: isCashTemplateId(templateId),
        );

/// Whether the user has answered about [txnId] or grouped it.
Future<bool> _decided(FincyDatabase db, int txnId) async {
  final row = await db
      .customSelect(
        'SELECT EXISTS (SELECT 1 FROM user_decisions WHERE txn_id = ?1) '
        'OR EXISTS (SELECT 1 FROM txn_group_members WHERE txn_id = ?1) AS d',
        variables: [Variable(txnId)],
      )
      .getSingle();
  return row.read<bool>('d');
}

/// Holds a second row of the payment of [of], told by another app. Its events
/// say so, so a later message can still tell the two apart.
Future<void> _holdTwin(FincyDatabase db, int txnId, {required int of}) async {
  if (await _decided(db, txnId)) return;
  await _hold(db, txnId);
  await (db.update(db.sourceEvents)..where(
        (e) => e.id.isInQuery(
          db.selectOnly(db.txnEvents)
            ..addColumns([db.txnEvents.eventId])
            ..where(db.txnEvents.txnId.equals(txnId)),
        ),
      ))
      .write(SourceEventsCompanion(reason: Value('$twinReasonPrefix$of')));
}

/// Whether the held row [txnId] waits only because no message of it was clear:
/// the user has not decided on it, and every message is marked [unclearReason]
/// or is a generic reading that would not count by itself. A row a rescan (#219), a second payment or a
/// typed entry holds has a message that would, so it stays held.
Future<bool> _heldAsUnclear(FincyDatabase db, int txnId) async {
  if (await _decided(db, txnId)) return false;
  final row = await db.transactionById(txnId);
  final events = await (db.select(db.sourceEvents).join([
    innerJoin(db.txnEvents, db.txnEvents.eventId.equalsExp(db.sourceEvents.id)),
  ])..where(db.txnEvents.txnId.equals(txnId))).get();
  return events.every((e) {
    final event = e.readTable(db.sourceEvents);
    return event.reason == unclearReason ||
        isGenericTemplateId(event.templateId) &&
            !genericCountsAlone(
              direction: Direction.values.byName(event.direction!),
              accountLast4: event.accountLast4,
              counterparty: event.counterparty,
              upiId: event.upiId,
              reference: event.reference,
              creditHint: row.creditHint,
              fromPaymentApp: event.channel == Channel.notification.name,
              cashWithdrawal: isCashTemplateId(event.templateId),
            );
  });
}

/// Counts the row [txnId] once a statement line confirms it, when it waits
/// only because no message of it was clear.
Future<void> promoteConfirmed(
  FincyDatabase db,
  int txnId,
  Direction direction,
) async {
  if (await _heldAsUnclear(db, txnId)) {
    await _promoteReview(db, txnId, direction);
  }
}

/// The same payment on another channel. A generic guess held in review is a
/// candidate only when nothing else is: a template row next to it is the
/// payment a later email or notification describes.
Future<CrossDecision> _crossChannelMatch(
  FincyDatabase db,
  Parser parser,
  Map<int, int> copies,
  PayeeBook payees,
  TransactionFacts facts,
  Channel channel, {
  required String? app,
  required bool clear,
  required bool debitCard,
  required bool cash,
}) async {
  final near = await db.transactionsNearAnyBank(
    amountPaise: facts.amount.value,
    direction: facts.direction.name,
    at: facts.occurredAt,
    window: widestWindow,
  );
  // A payment only a statement has seen has a day, not a time: those are
  // looked for two days around.
  final seen = {for (final r in near) r.id};
  final onDay = await db.statementTransactionsNear(
    amountPaise: facts.amount.value,
    direction: facts.direction.name,
    at: facts.occurredAt,
    window: statementWindow,
  );
  final kinds = await db.eventKindsOf({...seen, for (final r in onDay) r.id});
  final confirmed = await _confirmedTwins(db, kinds);
  // A row may be held beside one that is a copy since: that is the payment the
  // copy counts as, and none when it is the row itself.
  for (final MapEntry(key: id, value: held) in kinds.entries) {
    if (held.twinOf case final of? when copies.containsKey(of)) {
      final root = rootOf(copies, of);
      kinds[id] = _kindsAs(held, twinOf: root == id ? null : root);
    }
  }
  final fitting = [
    ...near,
    for (final r in onDay)
      if (!seen.contains(r.id) && isStatementOnly(_kindsOf(kinds, r).channels))
        r,
  ];
  final sure = [
    for (final r in fitting)
      if (confirmed.contains(r.id) ||
          !_isHeldGuess(r, _kindsOf(kinds, r)) ||
          // A possible twin says what the row it is held beside may be.
          _kindsOf(kinds, r).twinOf != null)
        r,
  ];
  CrossDecision among(List<TxnRow> rows, Map<int, _Shown> shown) =>
      matchAcrossChannels(
        facts: facts,
        channel: channel,
        isUnknownBank: parser.isUnknownBank,
        isListedBank: parser.isListedBank,
        sameBank: parser.sameBank,
        payees: payees,
        isBankApp: (package) => parser.notificationApp(package)?.bank != null,
        app: app,
        clear: clear,
        debitCard: debitCard,
        cash: cash,
        candidates: [
          for (final row in rows)
            _candidateOf(
              shown[row.id]?.row ?? row,
              shown[row.id]?.kinds ?? _kindsOf(kinds, row),
              confirmed: confirmed.contains(row.id),
            ),
        ],
      );
  CrossDecision decide(Map<int, _Shown> shown) {
    if (sure.isEmpty) return among(fitting, shown);
    final decision = among(sure, shown);
    // None of the sure rows fits: a held one may still be the payment.
    return decision is NoMatch && sure.length < fitting.length
        ? among(fitting, shown)
        : decision;
  }

  // A linked payment is one by any of its readings, never by the label the user
  // typed. What one reading says to hold beside it is held, unless another
  // joins it.
  final readings = await _readingsOf(
    db,
    parser,
    copies,
    fitting,
    at: facts.occurredAt,
    kinds: kinds,
  );
  final shown = {
    for (final MapEntry(key: id, value: options) in readings.entries)
      id: options.first,
  };
  final decision = decide(shown);
  final joinable = <int, _Shown>{};
  CrossDecision? hold;
  for (final MapEntry(key: id, value: options) in readings.entries) {
    for (final option in options) {
      final joined = decide({...shown, id: option});
      if (joined is MergeInto && joined.txnId == id) {
        joinable[id] = option;
        break;
      }
      // A twin says beside which payment.
      if (joined is TwinOf || joined is Ambiguous && hold == null) {
        hold = joined;
      }
    }
  }
  if (joinable.isNotEmpty) return decide({...shown, ...joinable});
  return decision is NoMatch ? hold ?? decision : decision;
}

/// A payment with copies as one of its readings shows it, and the templates of
/// the SMS of that reading.
typedef _Shown = ({TxnRow row, EventKinds kinds, List<String?> sms});

/// Each payment of [rows] that has copies, as each of its readings shows it:
/// under each account they name and each payee a message names. What a reading
/// does not say it leaves to the others, so it is never why another payment
/// fits; a label the user typed is no payee. Each has the time nearest [at].
Future<Map<int, List<_Shown>>> _readingsOf(
  FincyDatabase db,
  Parser parser,
  Map<int, int> copies,
  List<TxnRow> rows, {
  required DateTime at,
  Map<int, EventKinds>? kinds,
}) async {
  final kept = [
    for (final r in rows)
      if (copies.containsValue(r.id)) r,
  ];
  if (kept.isEmpty) return const {};
  kinds ??= await db.eventKindsOf([for (final r in kept) r.id]);
  final links = await sameReadings(db);
  final messages = await messagesOf(db, [for (final r in kept) r.id]);
  final shown = <int, List<_Shown>>{};
  for (final row in kept) {
    final under = copiesUnder(copies, row.id);
    final readings = links.readings(
      row,
      await (db.select(db.transactions)..where((t) => t.id.isIn(under))).get(),
      messages[row.id] ?? const {},
    );
    final told = [
      for (final r in readings)
        if (!r.typed && (r.row.counterparty ?? r.row.upiId) != null) r.row,
    ];
    // A row the user typed keeps its time when an SMS joins it; another row
    // takes the time of the SMS.
    final when = [
      row.occurredAt,
      for (final m in messages[row.id]?.values ?? const <SourceEvent>[])
        if (m.channel == Channel.sms.name) ?m.occurredAt,
    ].reduce((a, b) => b.difference(at).abs() < a.difference(at).abs() ? b : a);
    shown[row.id] = [
      for (final account in accountsOf(readings, banksOf(parser)))
        for (final payee in told.isEmpty ? [null] : told)
          (
            row: row.copyWith(
              occurredAt: when,
              bank: account.row.bank,
              accountLast4: Value(account.row.accountLast4),
              counterparty: Value(payee?.counterparty),
              upiId: Value(payee?.upiId),
              reference: Value(payee?.reference ?? row.reference),
            ),
            kinds: _kindsAs(
              _kindsOf(kinds, row),
              twinOf: _kindsOf(kinds, row).twinOf,
              templateIds: [for (final m in account.messages) m.templateId],
              open: account.open,
            ),
            sms: [
              for (final m in account.messages)
                if (m.channel == Channel.sms.name) m.templateId,
            ],
          ),
    ];
  }
  return shown;
}

/// The rows of [kinds] once held as a possible twin that the user said look
/// right: each counts as a payment of its own.
Future<Set<int>> _confirmedTwins(
  FincyDatabase db,
  Map<int, EventKinds> kinds,
) async {
  final twins = [
    for (final MapEntry(:key, :value) in kinds.entries)
      if (value.twinOf != null) key,
  ];
  if (twins.isEmpty) return const {};
  final decided =
      await (db.select(db.userDecisions)..where(
            (d) => d.txnId.isIn(twins) & d.kind.equals(decisionLooksRight),
          ))
          .get();
  return {for (final d in decided) d.txnId};
}

/// What [kinds] holds of [row]: nothing for a typed-in entry.
EventKinds _kindsOf(Map<int, EventKinds> kinds, TxnRow row) =>
    kinds[row.id] ??
    (
      channels: const {},
      templateIds: const [],
      notified: const [],
      messaged: const [],
      twinOf: null,
      open: false,
    );

/// [kinds] held beside [twinOf], with the templates and the open bank of one
/// reading when given.
EventKinds _kindsAs(
  EventKinds kinds, {
  required int? twinOf,
  List<String?>? templateIds,
  bool? open,
}) => (
  channels: kinds.channels,
  templateIds: templateIds ?? kinds.templateIds,
  notified: kinds.notified,
  messaged: kinds.messaged,
  twinOf: twinOf,
  open: open ?? kinds.open,
);

CrossCandidate _candidateOf(
  TxnRow row,
  EventKinds kinds, {
  bool confirmed = false,
}) {
  final debitCard = kinds.templateIds.any(debitCardTemplateIds.contains);
  return CrossCandidate(
    id: row.id,
    bank: row.bank,
    accountLast4: row.accountLast4,
    // Drift reads DateTime columns back in local time.
    occurredAt: row.occurredAt.toUtc(),
    channels: kinds.channels,
    counterparty: row.counterparty,
    upiId: row.upiId,
    reference: row.reference,
    debitCard: debitCard,
    cash: kinds.templateIds.any(isCashTemplateId),
    creditCard: !debitCard && row.method == PaymentMethod.card.name,
    notified: kinds.notified,
    messaged: kinds.messaged,
    openBank: kinds.open,
    counted: confirmed || row.ledgerClass != LedgerClass.needsReview.name,
    confirmed: confirmed,
    twinOf:
        row.ledgerClass == LedgerClass.needsReview.name &&
            kinds.channels.every((c) => c == Channel.notification)
        ? kinds.twinOf
        : null,
  );
}

/// Whether [row] is a generic guess held in review: only generic readings
/// made it and it does not count.
bool _isHeldGuess(TxnRow row, EventKinds kinds) =>
    row.ledgerClass == LedgerClass.needsReview.name &&
    kinds.templateIds.isNotEmpty &&
    kinds.templateIds.every(isGenericTemplateId);

/// A bank's own message for a payment an unlisted sender's message created
/// first: the payment now counts, as the bank's direction says.
Future<void> _promoteReview(FincyDatabase db, int txnId, Direction direction) =>
    (db.update(db.transactions)..where(
          (t) => t.id.equals(txnId) & t.ledgerClass.equals('needsReview'),
        ))
        .write(
          TransactionsCompanion(
            ledgerClass: Value(ledgerClassOf(direction).name),
          ),
        );

/// The nearest transaction that holds the other half of a companion pair: for
/// a companion SMS one with a detailed event and no companion yet, for a
/// detailed SMS one with a companion and no detailed event yet. Two detailed
/// SMS, or two companions, are never merged.
Future<TxnRow?> _mergePartner(
  FincyDatabase db,
  Parser parser,
  Map<int, int> copies,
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
  final readings = await _readingsOf(
    db,
    parser,
    copies,
    near,
    at: facts.occurredAt,
  );
  bool onAccount(TxnRow row) =>
      row.bank == facts.bank &&
      sameAccount(row.accountLast4, facts.accountLast4);
  bool pairs(List<String?> ids) {
    final hasCompanion = ids.any(
      (id) => id != null && parser.isCompanionTemplate(id),
    );
    final hasDetailed = ids.any(
      (id) => id != null && !parser.isCompanionTemplate(id),
    );
    return companion
        ? hasDetailed && !hasCompanion
        : hasCompanion && !hasDetailed;
  }

  for (final row in near) {
    final linked = readings[row.id];
    if (linked != null
        ? linked.any((s) => onAccount(s.row) && pairs(s.sms))
        : onAccount(row) && pairs(await db.templateIdsOf(row.id))) {
      return row;
    }
  }
  return null;
}

/// Whether [generic] and [template] positively describe one payment: the same
/// payee (first name, UPI id, or a name inside the other side's UPI handle),
/// or [bareConfirmation]: the generic is a bare "payment successful" text that
/// names no payee, account or reference at all. (A shared reference never gets
/// here: reconciliation links it first.)
bool _samePayment(
  Payee generic,
  Payee template, {
  required bool bareConfirmation,
}) {
  final (gUpi, tUpi) = (
    generic.upi?.toLowerCase(),
    template.upi?.toLowerCase(),
  );
  if (gUpi != null && gUpi == tUpi) return true;
  final gName = firstName(generic.name);
  if (gName != null && gName == firstName(template.name)) return true;
  if (nameInHandle(generic.name, tUpi) || nameInHandle(template.name, gUpi)) {
    return true;
  }
  return bareConfirmation && generic.name == null && gUpi == null;
}

/// The one SMS row a generic reading and a template reading of the same
/// payment meet in: same bank, amount and direction within the companion
/// window, not two different accounts or references, and positive evidence
/// that they are one payment ([_samePayment]). A generic SMS joins a row a
/// template read; a template SMS joins a row only generic readings made.
/// `twin` is the row when exactly one has that evidence. Otherwise `rivals`
/// are all the rows that fit: perhaps the same payment, perhaps another, so
/// the generic reading is held in review, out of the totals.
Future<({TxnRow? twin, List<TxnRow> rivals})> _genericTwin(
  FincyDatabase db,
  Parser parser,
  Map<int, int> copies,
  TransactionFacts facts, {
  required bool generic,
  required bool confirmation,
}) async {
  final near = await db.transactionsNear(
    bank: facts.bank,
    amountPaise: facts.amount.value,
    direction: facts.direction.name,
    at: facts.occurredAt,
    window: companionWindow,
  );
  final twins = <TxnRow>[];
  final rivals = <TxnRow>[];
  final incoming = (name: facts.counterparty?.value, upi: facts.upiId?.value);
  final readings = await _readingsOf(
    db,
    parser,
    copies,
    near,
    at: facts.occurredAt,
  );
  bool couldBe(TxnRow row) {
    // Two different references are two payments.
    final (ref, heldRef) = (facts.reference, row.reference);
    return row.bank == facts.bank &&
        (facts.accountLast4 == null ||
            row.accountLast4 == null ||
            sameAccount(row.accountLast4, facts.accountLast4)) &&
        (ref == null || heldRef == null || ref == heldRef);
  }

  // Whether a payment shown as [row], with the SMS of [templates], is the same;
  // null when it cannot be.
  bool? same(TxnRow row, List<String?> templates) {
    final ids = templates.whereType<String>();
    final templated = ids.any((id) => !isGenericTemplateId(id));
    // At most one generic and one template SMS per row.
    final fits = generic
        ? templated && !ids.any(isGenericTemplateId)
        : !templated;
    if (!couldBe(row) || !fits) return null;
    final held = (name: row.counterparty, upi: row.upiId);
    return generic
        ? _samePayment(incoming, held, bareConfirmation: confirmation)
        : _samePayment(
            held,
            incoming,
            bareConfirmation: ids.contains(genericConfirmationTemplateId),
          );
  }

  for (final row in near) {
    final verdicts = [
      if (readings[row.id] case final linked?) ...[
        for (final s in linked)
          if (s.sms.isNotEmpty) same(s.row, s.sms),
      ] else if (couldBe(row) &&
          (await db.channelsOf(row.id)).contains(Channel.sms))
        same(row, await db.templateIdsOf(row.id)),
    ];
    if (verdicts.contains(true)) {
      twins.add(row);
    } else if (verdicts.contains(false)) {
      rivals.add(row);
    }
  }
  return (
    twin: twins.length == 1 ? twins.single : null,
    // Two rows with evidence are as unclear as none: hold the guess.
    rivals: twins.length == 1 ? const <TxnRow>[] : [...twins, ...rivals],
  );
}

/// Copies what the detailed SMS knows onto the row a companion created: the
/// payee, reference, account, method and the payment's own time (the companion
/// only has the time it arrived). With [takeBank] the SMS also names the bank
/// (a row an app notification or an email made may not know it).
Future<void> _fillFrom(
  FincyDatabase db,
  TxnRow row,
  TransactionFacts facts, {
  bool takeBank = false,
}) => (db.update(db.transactions)..where((t) => t.id.equals(row.id))).write(
  TransactionsCompanion(
    occurredAt: Value(facts.occurredAt),
    counterparty: Value(facts.counterparty?.value ?? row.counterparty),
    upiId: Value(facts.upiId?.value ?? row.upiId),
    reference: Value(facts.reference ?? row.reference),
    accountLast4: Value(_longer(row.accountLast4, facts.accountLast4)),
    method: Value(facts.method.name),
    bank: takeBank ? Value(facts.bank) : const Value.absent(),
  ),
);

/// What an email or notification adds to a row an SMS made: only what the row
/// does not have yet.
Future<void> _fillMissing(
  FincyDatabase db,
  Parser parser,
  TxnRow row,
  TransactionFacts facts, {
  bool keepBank = false,
}) => (db.update(db.transactions)..where((t) => t.id.equals(row.id))).write(
  TransactionsCompanion(
    counterparty: Value(row.counterparty ?? facts.counterparty?.value),
    upiId: Value(row.upiId ?? facts.upiId?.value),
    reference: Value(row.reference ?? facts.reference),
    accountLast4: Value(_longer(row.accountLast4, facts.accountLast4)),
    bank: Value(
      !keepBank &&
              parser.isUnknownBank(row.bank) &&
              !parser.isUnknownBank(facts.bank)
          ? facts.bank
          : row.bank,
    ),
    method: Value(
      row.method == PaymentMethod.other.name ? facts.method.name : row.method,
    ),
  ),
);

String? _longer(String? held, String? incoming) =>
    held == null || (incoming != null && incoming.length > held.length)
    ? incoming
    : held;
