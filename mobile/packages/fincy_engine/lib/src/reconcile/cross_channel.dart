import '../domain/accounts.dart';
import '../domain/transaction.dart';
import '../ingest/channel.dart';
import 'payee.dart';

/// How far apart an email and the payment's other message can be.
const emailWindow = Duration(hours: 6);

/// How far apart a notification and the payment's other message can be.
const notificationWindow = Duration(minutes: 15);

/// How far apart two apps' notifications of one payment can be.
const twoAppsWindow = Duration(minutes: 2);

/// The widest window of any channel: the candidate query uses it.
const widestWindow = emailWindow;

/// How many IST days apart a message and a payment only a statement has seen
/// can be: the statement knows the day, not the time.
const statementDayTolerance = 1;

/// The widest gap that can still be [statementDayTolerance] IST days: the
/// statement query uses it.
const statementWindow = Duration(hours: 48);

const _istOffset = Duration(hours: 5, minutes: 30);

DateTime _istDay(DateTime utc) {
  final ist = utc.toUtc().add(_istOffset);
  return DateTime.utc(ist.year, ist.month, ist.day);
}

/// Whether a payment's [channels] are a statement alone.
bool isStatementOnly(Set<Channel> channels) =>
    channels.length == 1 && channels.contains(Channel.statement);

/// Whether a message of [incoming] and a payment already seen on [existing]
/// are close enough: any one pairing must fit. An email pairs with anything
/// within 6 h, a notification with an SMS within 15 min.
bool withinWindow(Channel incoming, Set<Channel> existing, Duration gap) =>
    existing.any(
      (c) =>
          gap <=
          (incoming == Channel.email || c == Channel.email
              ? emailWindow
              : notificationWindow),
    );

/// An existing transaction a new message might describe.
final class CrossCandidate {
  const CrossCandidate({
    required this.id,
    required this.bank,
    required this.accountLast4,
    required this.occurredAt,
    required this.channels,
    this.counterparty,
    this.upiId,
    this.reference,
    this.debitCard = false,
    this.cash = false,
    this.creditCard = false,
    this.notified = const [],
    this.messaged = const [],
    this.openBank = false,
    this.counted = true,
    this.twinOf,
  });

  /// The payment a message from [channel] tells of, which has no row yet.
  CrossCandidate.ofMessage(
    TransactionFacts facts,
    Channel channel, {
    required this.debitCard,
    required this.cash,
  }) : id = 0,
       bank = facts.bank,
       accountLast4 = facts.accountLast4,
       occurredAt = facts.occurredAt,
       channels = {channel},
       counterparty = facts.counterparty?.value,
       upiId = facts.upiId?.value,
       reference = facts.reference,
       notified = const [],
       messaged = const [],
       openBank = channel == Channel.notification && facts.accountLast4 == null,
       counted = true,
       twinOf = null,
       creditCard = !debitCard && facts.method == PaymentMethod.card;

  final int id;
  final String bank;
  final String? accountLast4;
  final DateTime occurredAt;

  /// The channels of the events this transaction already holds.
  final Set<Channel> channels;

  /// The payee the transaction already holds, if any.
  final String? counterparty;
  final String? upiId;

  /// The reference the transaction already holds, if any.
  final String? reference;

  /// Its ending is a debit card's, not the account's.
  final bool debitCard;

  /// A message of it told of cash from a machine.
  final bool cash;

  /// Spent by a card not known to be a debit card.
  final bool creditCard;

  /// The packages and times of the notifications it holds.
  final List<({String app, DateTime at})> notified;

  /// The channels and times of the SMS and emails it holds.
  final List<({Channel channel, DateTime at})> messaged;

  /// Only notifications naming no account tell of it: a bank's own app can
  /// pay from another bank's account, so its bank is not known.
  final bool openBank;

  /// Whether it is in the totals, not waiting in review.
  final bool counted;

  /// The counted row it is held beside, as a possible twin of its payment.
  final int? twinOf;

  /// Whether nothing it holds rules out cash from a machine: a UPI id or
  /// reference, a payee and a credit card all do.
  bool get couldBeCash =>
      cash ||
      upiId == null &&
          !creditCard &&
          narrationCouldBeCash(counterparty, reference);
}

/// Whether a payment with this [payee] and [reference] could be cash.
bool narrationCouldBeCash(String? payee, String? reference) =>
    !(payee != null && notCashNarration.hasMatch(payee)) &&
    (payee != null && _machineNarration.hasMatch(payee) ||
        (payee == null || _cashNarration.hasMatch(payee)) &&
            (reference == null || !_railReference.hasMatch(reference)));

/// A statement row starting with how it was paid is no cash, whatever follows.
final notCashNarration = RegExp(
  r'^(?:POS|ACH|CHQ|EMI|NEFT)\b',
  caseSensitive: false,
);

final _railReference = RegExp(r'^\d{12}$');

/// What a statement calls cash from a machine: "ATM CASH", "NFS", and HDFC's
/// "ATW", "NWD" and "EAW".
const _machineWords = 'atm|wdl|withdrawal|cwdr|nfs|atw|nwd|eaw';
final _cashNarration = RegExp(
  '\\b(?:cash|$_machineWords)\\b',
  caseSensitive: false,
);

/// Cash whatever the reference beside it: a machine gives its withdrawals 12
/// digits too. Only where the row starts with it, after words such as "TO" or
/// "CASH": inside a name it may be a shop's, and so may "cash" alone.
final _machineNarration = RegExp(
  '^\\s*(?:(?:to|by|self|cash|withdrawal|transfer)\\s+)*(?:$_machineWords)\\b(?!.*\\b(?:upi|imps|neft)\\b)',
  caseSensitive: false,
);

/// Whether [a] and [b], one amount at one bank under two endings, may be one
/// payment: one names a debit card and the other its account. Cash is only
/// ever one payment with something that could be cash too.
bool cardAndAccount(CrossCandidate a, CrossCandidate b) =>
    a.debitCard != b.debitCard &&
    (!a.cash && !b.cash || a.couldBeCash && b.couldBeCash);

/// Whether one of [a] and [b] is cash and the other went to a UPI id.
bool _cashAgainstUpi(CrossCandidate a, CrossCandidate b) =>
    a.cash && !b.cash && b.upiId != null ||
    b.cash && !a.cash && a.upiId != null;

/// Whether an SMS of [own] and the SMS that made [other] may tell of one
/// payment, as ingest joins them: minutes apart at one bank and account, and
/// not of the [sameKind]: two of a kind are two payments.
bool mayBeOneSms(
  CrossCandidate own,
  CrossCandidate other, {
  required bool sameKind,
}) =>
    !sameKind &&
    own.bank == other.bank &&
    own.occurredAt.difference(other.occurredAt).abs() <= companionWindow &&
    _accountFits(own.accountLast4, other.accountLast4);

/// Whether [a] and [b], one amount at one bank, may be one payment.
bool mayBeOnePayment(CrossCandidate a, CrossCandidate b) =>
    !_cashAgainstUpi(a, b) &&
    (_accountFits(a.accountLast4, b.accountLast4) || cardAndAccount(a, b));

/// What to do with a message that has no reference match.
sealed class CrossDecision {
  const CrossDecision();
}

final class MergeInto extends CrossDecision {
  const MergeInto(this.txnId, {this.twins = const [], this.promote = false});

  final int txnId;

  /// Counted rows that are this payment told again by another app: they are
  /// held as possible twins of [txnId].
  final List<int> twins;

  /// [txnId] was a held possible twin and is now a payment of its own.
  final bool promote;
}

/// The message gets its own row, held as a possible twin of [txnId].
final class TwinOf extends CrossDecision {
  const TwinOf(this.txnId);

  final int txnId;
}

/// Two or more transactions fit: the message gets its own row, marked unsure.
final class Ambiguous extends CrossDecision {
  const Ambiguous();
}

final class NoMatch extends CrossDecision {
  const NoMatch();
}

/// Decides whether [facts], read from [channel] (a notification of the package
/// [app]), describe one of [candidates], which have the same amount and
/// direction. A candidate must not hold an event of [channel] yet (but for
/// another app's notification, below), its bank and account must be compatible
/// (equal, or one side unknown or missing), it must be inside a window of one
/// of its channel pairings, and its payee must not confidently conflict with
/// the message's ([PayeeBook.conflict]). Exactly one fits: merge. Several:
/// ambiguous.
///
/// Where several apps may tell of one payment, this table rules. N is the
/// incoming notification, R an existing row; "conflict" is
/// [PayeeBook.conflict], "agrees" is [PayeeBook.agrees], a bank app is one
/// [isBankApp] knows the bank of. An app never joins a row it told of already.
///
/// | | Case | Result |
/// |---|---|---|
/// | T1 | R holds an SMS or email; N names its known bank and account within 15 minutes of that message; no conflict | join |
/// | T1 | else R holds no other app's notification | the rules above |
/// | T1 | else N within 2 minutes of that notification; no conflict | join |
/// | T1 | else one of R and N is a bank app, the other not, R counts, the payee does not disagree and the message is within 15 minutes | N is held as a possible twin |
/// | T2 | R holds only other apps' notifications; N within 2 minutes; conflict | two counted rows |
/// | T2 | agrees, or cannot tell | join |
/// | T2 | disagrees, no conflict, one a bank app and the other not | N is held as a possible twin |
/// | T2 | disagrees, no conflict, any other pair | two counted rows |
/// | T2 | over 2 minutes | two counted rows |
/// | T3 | an SMS or email fits several rows of notifications only | a counted row before a held twin; then the same account, an agreeing payee, the nearest |
/// | T3 | a held possible twin | joined and counted only when the row it is held beside conflicts with the message |
/// | T4 | that message holds another of those rows as a twin | only when it is [clear] (read for sure, from a listed bank), one row is a bank app's and the other not, payees do not disagree, and both rows and the message lie within 15 minutes of each other |
/// | T4 | a message that is not [clear] fits several | ambiguous; it holds nothing and relabels no counted row |
/// | T5 | a bank app's alert with no account and a statement-only row of another bank | join only when agrees |
///
/// A bank app can pay from another bank's account, so an alert naming no
/// account fits any bank; an SMS or email of another bank joins it only when
/// the payees do not disagree.
///
/// A payment only a statement has seen has a day, not a time: any message of
/// the same IST day or the day either side is inside its window, and its bank
/// is compared by [sameBank] (two names of one bank), so that a later SMS,
/// email or notification joins the row the import added instead of making a
/// second one.
///
/// A [debitCard] message names the card's ending and a statement the account's,
/// so it also fits a statement-only payment of its bank under another ending,
/// as the importer matches the two the other way round. Such a row is taken
/// only when nothing fits by account. [cash] from a machine fits only what
/// could be cash (see [cardAndAccount]); beside a message naming the other
/// ending it is held, as the two may be one withdrawal.
CrossDecision matchAcrossChannels({
  required TransactionFacts facts,
  required Channel channel,
  required List<CrossCandidate> candidates,
  required bool Function(String bank) isUnknownBank,
  required bool Function(String a, String b) sameBank,
  required bool Function(String app) isBankApp,
  required PayeeBook payees,
  String? app,
  bool clear = true,
  bool debitCard = false,
  bool cash = false,
}) {
  if (facts.direction == Direction.unknown) return const NoMatch();
  final incoming = payees.resolve((
    name: facts.counterparty?.value,
    upi: facts.upiId?.value,
  ));
  final own = CrossCandidate.ofMessage(
    facts,
    channel,
    debitCard: debitCard,
    cash: cash,
  );
  final notification = channel == Channel.notification;
  ResolvedPayee payeeOf(CrossCandidate c) =>
      payees.resolve((name: c.counterparty, upi: c.upiId));
  // A notification app shows the name from the user's contacts.
  bool conflicts(CrossCandidate c, {bool? people}) => payees.conflict(
    incoming,
    payeeOf(c),
    people:
        people ??
        !notification &&
            (c.channels.contains(Channel.sms) ||
                c.channels.contains(Channel.email) ||
                isStatementOnly(c.channels)),
  );
  bool fromBankApp(CrossCandidate c) => c.notified.any((n) => isBankApp(n.app));
  bool oneBankApp(CrossCandidate c) =>
      app != null && isBankApp(app) != fromBankApp(c);
  bool near(DateTime a, DateTime b, Duration window) =>
      a.difference(b).abs() <= window;
  final byId = {for (final c in candidates) c.id: c};

  final byAccount = <CrossCandidate>[];
  final byCard = <CrossCandidate>[];
  final twinned = <CrossCandidate>[];
  var doubt = false;
  for (final c in candidates) {
    // No events: a typed-in entry, which no message describes.
    if (c.channels.isEmpty) continue;
    if (c.twinOf != null) {
      final beside = byId[c.twinOf];
      if (notification || !clear || beside == null || !conflicts(beside)) {
        continue;
      }
    }
    final anotherApp = notification && c.channels.contains(channel);
    final otherBank =
        !isUnknownBank(own.bank) &&
        !isUnknownBank(c.bank) &&
        !sameBank(own.bank, c.bank);
    if (!anotherApp && c.channels.contains(channel) ||
        !_bankFits(own, c, isUnknownBank, sameBank) ||
        !_timeFits(channel, facts.occurredAt, c) ||
        !_referenceFits(facts.reference, c) ||
        _cashAgainstUpi(own, c)) {
      continue;
    }
    // A bank app's alert with no account meeting another bank's message.
    if (otherBank && (own.openBank || c.openBank)) {
      final agreed = payees.agrees(incoming, payeeOf(c));
      if (isStatementOnly(c.channels)) {
        if (agreed != true) continue;
      } else if (agreed == false && !(anotherApp && c.messaged.isEmpty)) {
        continue;
      }
    }
    if (!anotherApp) {
      if (conflicts(c)) continue;
    } else {
      if (app == null || c.notified.any((n) => n.app == app)) continue;
      final atOnce = c.notified.any(
        (n) => near(n.at, facts.occurredAt, twoAppsWindow),
      );
      final vouching = c.messaged.any(
        (m) => near(m.at, facts.occurredAt, notificationWindow),
      );
      final sameKnownAccount =
          !isUnknownBank(own.bank) &&
          !isUnknownBank(c.bank) &&
          sameBank(own.bank, c.bank) &&
          own.accountLast4 != null &&
          c.accountLast4 != null &&
          sameAccount(own.accountLast4, c.accountLast4);
      final possibleTwin =
          c.counted &&
          oneBankApp(c) &&
          _accountFits(own.accountLast4, c.accountLast4);
      if (vouching && sameKnownAccount && !conflicts(c, people: false)) {
        // Joins on the SMS or email that names the account.
      } else if (!atOnce) {
        if (vouching &&
            possibleTwin &&
            !conflicts(c, people: false) &&
            payees.agrees(incoming, payeeOf(c)) != false) {
          twinned.add(c);
        }
        continue;
      } else if (conflicts(c, people: true)) {
        continue;
      } else if (c.messaged.isEmpty &&
          payees.agrees(incoming, payeeOf(c)) == false) {
        if (possibleTwin) twinned.add(c);
        continue;
      }
    }
    if (_accountFits(facts.accountLast4, c.accountLast4)) {
      byAccount.add(c);
    } else if (cardAndAccount(own, c) && sameBank(facts.bank, c.bank)) {
      if (debitCard && isStatementOnly(c.channels)) {
        byCard.add(c);
      } else if (cash || c.cash) {
        // Perhaps this withdrawal under its card's ending: not joined, not
        // counted twice.
        doubt = true;
      }
    }
  }
  final fitting = byAccount.isEmpty ? byCard : byAccount;
  if (fitting.isEmpty) {
    if (twinned.isNotEmpty) {
      return TwinOf(_preferred(own, twinned, incoming, payees).first.id);
    }
    return doubt ? const Ambiguous() : const NoMatch();
  }
  if (fitting.length == 1) {
    final only = fitting.single;
    return MergeInto(only.id, promote: only.twinOf != null);
  }
  // T3: only an SMS or email chooses between rows apps made.
  if (notification ||
      !clear ||
      fitting.any(
        (c) => c.channels.any((held) => held != Channel.notification),
      )) {
    return const Ambiguous();
  }
  final counted = [
    for (final c in fitting)
      if (c.counted && c.twinOf == null) c,
  ];
  final sorted = _preferred(
    own,
    counted.isEmpty ? fitting : counted,
    incoming,
    payees,
  );
  final chosen = sorted.first;
  bool told(CrossCandidate c) =>
      chosen.counted &&
      c.counted &&
      fromBankApp(c) != fromBankApp(chosen) &&
      payees.agrees(payeeOf(c), payeeOf(chosen)) != false &&
      !payees.conflict(payeeOf(c), payeeOf(chosen)) &&
      near(c.occurredAt, chosen.occurredAt, notificationWindow) &&
      near(c.occurredAt, facts.occurredAt, notificationWindow) &&
      near(chosen.occurredAt, facts.occurredAt, notificationWindow);
  return MergeInto(
    chosen.id,
    twins: [
      for (final c in sorted.skip(1))
        if (told(c)) c.id,
    ],
    promote: chosen.twinOf != null,
  );
}

/// [rows] in the order a message of [own] takes them: the same account, then
/// an agreeing payee, then the nearest in time.
List<CrossCandidate> _preferred(
  CrossCandidate own,
  List<CrossCandidate> rows,
  ResolvedPayee incoming,
  PayeeBook payees,
) {
  int rank(CrossCandidate c) {
    final account =
        own.accountLast4 != null &&
        c.accountLast4 != null &&
        sameAccount(own.accountLast4, c.accountLast4);
    final payee = payees.agrees(
      incoming,
      payees.resolve((name: c.counterparty, upi: c.upiId)),
    );
    return (account ? 0 : 2) + (payee == true ? 0 : 1);
  }

  Duration gap(CrossCandidate c) =>
      c.occurredAt.difference(own.occurredAt).abs();
  return [...rows]..sort((a, b) {
    final byRank = rank(a).compareTo(rank(b));
    return byRank != 0 ? byRank : gap(a).compareTo(gap(b));
  });
}

bool _bankFits(
  CrossCandidate incoming,
  CrossCandidate c,
  bool Function(String) isUnknownBank,
  bool Function(String, String) sameBank,
) =>
    incoming.bank == c.bank ||
    incoming.openBank ||
    c.openBank ||
    isUnknownBank(incoming.bank) ||
    isUnknownBank(c.bank) ||
    isStatementOnly(c.channels) && sameBank(incoming.bank, c.bank);

/// A statement row is on a day; every other row is inside a channel window.
bool _timeFits(Channel incoming, DateTime at, CrossCandidate c) =>
    isStatementOnly(c.channels)
    ? _istDay(c.occurredAt).difference(_istDay(at)).inDays.abs() <=
          statementDayTolerance
    : withinWindow(incoming, c.channels, c.occurredAt.difference(at).abs());

bool _accountFits(String? a, String? b) =>
    a == null || b == null || sameAccount(a, b);

/// The reference numbers every channel of one payment shares: the 12-digit
/// UPI/IMPS RRN, and the 16 or 22 character NEFT/RTGS UTR. Any other shape may
/// be a bank's own number, which the other channel need not carry.
final _sharedReferenceKinds = [
  RegExp(r'^\d{12}$'),
  RegExp(r'^[A-Z]{4}[A-Z0-9]\d{11}(\d{6})?$', caseSensitive: false),
];

/// Two different references of one kind are two payments. A statement row is
/// on a day only, so a daily same-amount payment could otherwise join the
/// wrong day: there any two different references are two payments.
bool _referenceFits(String? incoming, CrossCandidate c) {
  final held = c.reference;
  if (incoming == null || incoming.isEmpty) return true;
  if (held == null || held.isEmpty) return true;
  if (incoming.toUpperCase() == held.toUpperCase()) return true;
  return !isStatementOnly(c.channels) &&
      !_sharedReferenceKinds.any(
        (kind) => kind.hasMatch(incoming) && kind.hasMatch(held),
      );
}
