import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';

import '../domain/accounts.dart';
import '../domain/time.dart';
import '../domain/transaction.dart';
import '../engine.dart' show manualBank;
import '../ingest/channel.dart';
import '../parse/generic.dart';
import '../pipeline/cash_parts.dart';
import '../pipeline/same_payment.dart';
import '../reconcile/cross_channel.dart' show narrationCouldBeCash;
import '../store/database.dart';
import 'statement_reader.dart';

/// What importing a statement would do.
final class StatementPreview {
  const StatementPreview({
    required this.alreadyInFincy,
    required this.toAdd,
    required this.unreadable,
  });

  /// Rows that match a payment Fincy already has.
  final int alreadyInFincy;

  /// Rows Fincy would add.
  final int toAdd;

  /// Rows the reader could not check, never added.
  final int unreadable;
}

const _istOffset = Duration(hours: 5, minutes: 30);

/// How far a statement day may be from the ledger row's day and still match.
const _dayTolerance = 1;

/// How one statement row relates to the ledger.
final class _Planned {
  _Planned(this.row, this.externalId);

  final StatementRow row;
  final String externalId;

  /// True when the row was imported before.
  bool known = false;

  /// The ledger row the statement row stands for, once matched.
  _Ledger? match;

  /// Set for rows to add.
  DateTime? addAt;

  bool get present => known || match != null;

  /// The ledger time of a present row.
  DateTime? at;
}

final class _Ledger {
  _Ledger(
    this.row, {
    required this.days,
    required this.typedIn,
    this.byCard = false,
    this.card,
    this.cash = false,
  });

  final TxnRow row;

  /// The row's day and its copies': the statement may date the payment by any.
  final List<DateTime> days;

  /// How far [day] is from the nearest of [days].
  int daysFrom(DateTime day) =>
      days.map((d) => d.difference(day).inDays.abs()).reduce(min);

  /// The user typed this row in: no message stands behind it.
  final bool typedIn;

  /// A debit card payment of the statement's bank under the card's ending.
  final bool byCard;

  /// The card's ending, when [byCard].
  final String? card;

  /// Cash from a machine.
  final bool cash;
}

/// How the engine tells whether a ledger row's bank is the statement's bank.
typedef BankMatch = ({
  bool Function(String a, String b) sameBank,
  bool Function(String bank) isUnknownBank,
});

/// One reading of a payment: its row, the templates of the messages that came
/// to it, and whether the user typed it in.
typedef _Reading = ({TxnRow row, List<String?> templates, bool typed});

/// The accounts that [readings] of one payment name between them. Readings
/// that fit each other are joined: one with no bank or no account ending says
/// nothing against one that has it, and alone would fit any statement. The one
/// that says most speaks for the rest, a message before a typed entry, and has
/// the templates of all.
List<_Reading> _accountsOf(List<_Reading> readings, BankMatch banks) {
  bool named(TxnRow r) => r.bank != manualBank && !banks.isUnknownBank(r.bank);
  int weight(_Reading r) =>
      (named(r.row) ? 2 : 0) +
      (r.row.accountLast4 == null ? 0 : 2) +
      (r.typed ? 0 : 1);
  bool fit(TxnRow a, TxnRow b) =>
      (!named(a) || !named(b) || banks.sameBank(a.bank, b.bank)) &&
      (a.accountLast4 == null ||
          b.accountLast4 == null ||
          sameAccount(a.accountLast4, b.accountLast4));
  final accounts = <_Reading>[];
  for (var w = 5; w >= 0; w--) {
    for (final r in readings.where((r) => weight(r) == w)) {
      final at = accounts.indexWhere((a) => fit(a.row, r.row));
      if (at < 0) {
        accounts.add(r);
        continue;
      }
      final (:row, :templates, :typed) = accounts[at];
      final (ending, other) = (row.accountLast4 ?? '', r.row.accountLast4);
      accounts[at] = (
        row: row.copyWith(
          bank: named(row) || !named(r.row) ? row.bank : r.row.bank,
          // An ending may be masked to fewer digits: the longer says more.
          accountLast4: other != null && other.length > ending.length
              ? Value(other)
              : const Value.absent(),
        ),
        templates: [...templates, ...r.templates],
        typed: typed,
      );
    }
  }
  return accounts;
}

DateTime _istDay(DateTime utc) {
  final ist = utc.toUtc().add(_istOffset);
  return DateTime.utc(ist.year, ist.month, ist.day);
}

String _dateKey(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

/// Keyed hash of what makes a statement row this row, so a re-import finds it.
String _externalIdOf(List<int> key, String account, StatementRow row) {
  final text =
      '$account|${_dateKey(row.day)}|${row.amount.value}|'
      '${row.direction.name}|${row.balance.value}|${row.positionInDay}';
  return Hmac(sha256, key).convert(utf8.encode(text)).toString();
}

/// Matches every row of [reading] to the ledger, one to one, and works out
/// the time of each row to add. Deterministic: UTR matches first, then rows on
/// the account, then debit card payments under the card's own ending; within
/// each by closest day, then oldest ledger id; rows in statement order. A row
/// that debit cards of two endings fit is ambiguous and matches neither.
Future<List<_Planned>> _plan(
  FincyDatabase db,
  List<int> key,
  StatementReading reading, {
  required String bank,
  required String? accountLast4,
  required BankMatch banks,
}) async {
  final rows = reading.rows;
  if (rows.isEmpty) return const [];
  final account = accountLast4 ?? '';
  final planned = [
    for (final r in rows) _Planned(r, _externalIdOf(key, account, r)),
  ];
  final from = rows.map((r) => r.day).reduce((a, b) => a.isBefore(b) ? a : b);
  final to = rows.map((r) => r.day).reduce((a, b) => a.isAfter(b) ? a : b);
  const margin = Duration(days: _dayTolerance + 1);
  final links = await sameReadings(db);
  final copies = links.copies;
  final copyRows = <int, List<TxnRow>>{};
  for (final c in await (db.select(
    db.transactions,
  )..where((t) => t.id.isIn(copies.keys))).get()) {
    (copyRows[rootOf(copies, c.id)] ??= []).add(c);
  }
  final inRange =
      await (db.select(db.transactions)..where(
            (t) =>
                // A kept row may be out of range while a copy of it is not.
                t.id.isIn(copyRows.keys) |
                t.occurredAt.isBiggerOrEqualValue(
                      from.subtract(margin + _istOffset),
                    ) &
                    t.occurredAt.isSmallerThanValue(
                      to.add(margin + const Duration(days: 1)),
                    ),
          ))
          .get();
  final stamps = await _stampsOf(db, [for (final t in inRange) t.id]);
  // A reading is on the statement's account by the same bank (by bank, not
  // spelling), a payment-app or unknown bank, or being typed in by the user,
  // and an account that is the same ending or not named. A debit card payment
  // of the same bank counts too, whatever ending it names. A card payment that
  // names none may be a credit card's: it never counts.
  final cash = await cashParts(db);
  _Ledger? candidate(TxnRow t) {
    // Cash of a split share: no bank ever lists it. A copy is the payment it
    // is linked to, listed once.
    if (cash.containsKey(t.id) || copies.containsKey(t.id)) return null;
    final events = stamps[t.id] ?? const <int, String?>{};
    final under = copyRows[t.id] ?? const <TxnRow>[];
    final days = [
      _istDay(t.occurredAt),
      for (final c in under) _istDay(c.occurredAt),
    ];
    // The messages of every copy are on the kept row: each reading is judged
    // by its own, and one is enough, since the user said they are one payment.
    final brought = {for (final c in under) ...links.events[c.id]!};
    _Reading reading(TxnRow row, List<String?> templates) => (
      row: links.unfilled(row),
      templates: templates,
      typed: templates.isEmpty || links.typed.contains(row.id),
    );
    final readings = [
      reading(t, [
        for (final MapEntry(:key, :value) in events.entries)
          if (!brought.contains(key)) value,
      ]),
      for (final c in under)
        reading(c, [for (final e in links.events[c.id]!) events[e]]),
    ];
    _Ledger? byCard;
    for (final (:row, :templates, :typed) in _accountsOf(readings, banks)) {
      final debitCard = templates.any(debitCardTemplateIds.contains);
      final sameBank = banks.sameBank(row.bank, bank);
      // A typed bank is open only while no other reading is there to doubt it.
      final anyBank =
          banks.isUnknownBank(row.bank) ||
          typed && (under.isEmpty || row.bank == manualBank);
      final onAccount =
          (sameBank || anyBank) &&
          (accountLast4 == null ||
              (row.accountLast4 == null
                  ? typed || debitCard || row.method != PaymentMethod.card.name
                  : sameAccount(row.accountLast4, accountLast4)));
      if (onAccount) {
        return _Ledger(t, days: days, typedIn: events.isEmpty);
      }
      if (debitCard && sameBank) {
        byCard ??= _Ledger(
          t,
          days: days,
          typedIn: false,
          card: row.accountLast4,
          byCard: true,
          cash: templates.any(isCashTemplateId),
        );
      }
    }
    return byCard;
  }

  final ledger = [for (final t in inRange) ?candidate(t)]
    ..sort((a, b) => a.row.id.compareTo(b.row.id));
  final used = <int>{};

  // Rows imported before keep their ledger row out of the pool.
  final known = await _knownTxns(db, [for (final p in planned) p.externalId]);
  for (final p in planned) {
    final txn = known[p.externalId];
    if (txn == null) continue;
    p.known = true;
    p.at = txn.occurredAt.toUtc();
    used.add(txn.id);
  }

  bool fits(_Planned p, _Ledger l) =>
      !used.contains(l.row.id) &&
      l.row.direction == p.row.direction.name &&
      l.row.amountPaise == p.row.amount.value &&
      l.daysFrom(p.row.day) <= _dayTolerance;

  bool sameUtr(_Planned p, _Ledger l) {
    final ref = p.row.reference;
    return ref != null && ref.isNotEmpty && l.row.reference == ref;
  }

  void assign(bool Function(_Planned, _Ledger) wanted) {
    for (final p in planned) {
      if (p.present) continue;
      final options = [
        for (final l in ledger)
          if (fits(p, l) && wanted(p, l)) l,
      ];
      if (options.isEmpty) continue;
      // Two cards, one account: which of them is its card is unknown.
      if (options.every((l) => l.byCard) &&
          {for (final l in options) l.card}.length > 1) {
        continue;
      }
      options.sort((a, b) {
        // A row a message made is the likelier payment than one typed in.
        if (a.typedIn != b.typedIn) return a.typedIn ? 1 : -1;
        final byDay = a.daysFrom(p.row.day).compareTo(b.daysFrom(p.row.day));
        return byDay != 0 ? byDay : a.row.id.compareTo(b.row.id);
      });
      final pick = options.first;
      used.add(pick.row.id);
      p.match = pick;
      p.at = pick.row.occurredAt.toUtc();
    }
  }

  assign(sameUtr);
  bool cashRuledOut(_Planned p, _Ledger l) => l.cash && p.row.notCash;
  assign((p, l) => !l.byCard && !cashRuledOut(p, l));
  // Another card's or account's purchase is never this card's cash.
  assign(
    (p, l) =>
        l.byCard &&
        !cashRuledOut(p, l) &&
        (!l.cash || narrationCouldBeCash(p.row.payee?.value, p.row.reference)),
  );

  // An added row sits just after the nearest earlier row of its day, else
  // just before the nearest later matched one, else at noon IST, so it falls
  // inside the same balance window the statement puts it in. A matched row
  // from an adjacent IST day is no anchor: the added row stays on its day.
  for (var i = 0; i < planned.length; i++) {
    final p = planned[i];
    if (p.present) continue;
    DateTime? at;
    for (var j = i - 1; j >= 0; j--) {
      if (planned[j].row.day != p.row.day) break;
      final prior = planned[j].at ?? planned[j].addAt;
      if (prior != null && _istDay(prior) == p.row.day) {
        at = prior.add(const Duration(seconds: 1));
        break;
      }
    }
    if (at == null) {
      for (var j = i + 1; j < planned.length; j++) {
        if (planned[j].row.day != p.row.day) break;
        final next = planned[j].at;
        if (next != null && _istDay(next) == p.row.day) {
          at = next.subtract(const Duration(seconds: 1));
          break;
        }
      }
    }
    p.addAt =
        at ??
        istToUtc(
          year: p.row.day.year,
          month: p.row.day.month,
          day: p.row.day.day,
          hour: 12,
          minute: 0,
          second: 0,
        );
  }
  return planned;
}

/// The template id of each source event of each of [txnIds] that has any.
Future<Map<int, Map<int, String?>>> _stampsOf(
  FincyDatabase db,
  List<int> txnIds,
) async {
  final query = db.select(db.txnEvents).join([
    innerJoin(
      db.sourceEvents,
      db.sourceEvents.id.equalsExp(db.txnEvents.eventId),
    ),
  ])..where(db.txnEvents.txnId.isIn(txnIds));
  final stamps = <int, Map<int, String?>>{};
  for (final r in await query.get()) {
    final link = r.readTable(db.txnEvents);
    (stamps[link.txnId] ??= {})[link.eventId] = r.read(
      db.sourceEvents.templateId,
    );
  }
  return stamps;
}

/// The ledger row of each already-imported statement row, by external id.
Future<Map<String, TxnRow>> _knownTxns(
  FincyDatabase db,
  List<String> externalIds,
) async {
  final query =
      db.select(db.sourceEvents).join([
        innerJoin(
          db.txnEvents,
          db.txnEvents.eventId.equalsExp(db.sourceEvents.id),
        ),
        innerJoin(
          db.transactions,
          db.transactions.id.equalsExp(db.txnEvents.txnId),
        ),
      ])..where(
        db.sourceEvents.channel.equals(Channel.statement.name) &
            db.sourceEvents.externalId.isIn(externalIds),
      );
  return {
    for (final r in await query.get())
      r.read(db.sourceEvents.externalId)!: r.readTable(db.transactions),
  };
}

/// Counts what [importStatement] would do, without writing.
Future<StatementPreview> previewStatementRows(
  FincyDatabase db,
  List<int> key,
  StatementReading reading, {
  required String bank,
  required String? accountLast4,
  required BankMatch banks,
}) async {
  final planned = await _plan(
    db,
    key,
    reading,
    bank: bank,
    accountLast4: accountLast4,
    banks: banks,
  );
  final present = planned.where((p) => p.present).length;
  return StatementPreview(
    alreadyInFincy: present,
    toAdd: planned.length - present,
    unreadable: reading.unreadable,
  );
}

/// Adds the statement rows the ledger lacks and returns how many. The caller
/// classifies afterwards. Rows go straight in: the import does its own
/// matching against the ledger. A later message for the same payment finds
/// the row through the cross channel match, which takes a statement row for a
/// payment whose time is only a day (see `matchAcrossChannels`).
Future<int> addStatementRows(
  FincyDatabase db,
  List<int> key,
  StatementReading reading, {
  required String bank,
  required String? accountLast4,
  required BankMatch banks,
}) => db.transaction(() async {
  final planned = await _plan(
    db,
    key,
    reading,
    bank: bank,
    accountLast4: accountLast4,
    banks: banks,
  );
  var added = 0;
  for (final p in planned) {
    final at = p.addAt;
    if (at == null) continue;
    final row = p.row;
    final eventId = await db
        .into(db.sourceEvents)
        .insert(
          SourceEventsCompanion.insert(
            sender: 'statement',
            fingerprint: p.externalId,
            receivedAt: at,
            outcome: 'parsed',
            amountPaise: Value(row.amount.value),
            direction: Value(row.direction.name),
            occurredAt: Value(at),
            bank: Value(bank),
            accountLast4: Value(accountLast4),
            counterparty: Value(row.payee?.value),
            reference: Value(row.reference),
            method: Value(PaymentMethod.other.name),
            channel: Value(Channel.statement.name),
            externalId: Value(p.externalId),
            balancePaise: Value(row.balance.value),
          ),
        );
    final txnId = await db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            amountPaise: row.amount.value,
            direction: row.direction.name,
            ledgerClass: ledgerClassOf(row.direction).name,
            occurredAt: at,
            bank: bank,
            accountLast4: Value(accountLast4),
            counterparty: Value(row.payee?.value),
            reference: Value(row.reference),
            method: PaymentMethod.other.name,
          ),
        );
    await db
        .into(db.txnEvents)
        .insert(TxnEventsCompanion.insert(txnId: txnId, eventId: eventId));
    added++;
  }
  return added;
});
