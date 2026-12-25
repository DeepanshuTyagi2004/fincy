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
    this.confirmed = false,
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
       confirmed = false,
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

  /// The packages, times and payees of the notifications it holds.
  final List<({String app, DateTime at, String? name, String? upi})> notified;

  /// The channels and times of the SMS and emails it holds.
  final List<({Channel channel, DateTime at})> messaged;

  /// Only notifications naming no account tell of it: a bank's own app can
  /// pay from another bank's account, so its bank is not known.
  final bool openBank;

  /// Whether it is in the totals, not waiting in review.
  final bool counted;

  /// It was a possible twin and the user said it looks right: [twinOf] then
  /// only says beside which row it was held.
  final bool confirmed;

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
  const MergeInto(
    this.txnId, {
    this.twins = const [],
    this.released = const [],
    this.promote = false,
  });

  final int txnId;

  /// Counted rows that are this payment told again by another app: they are
  /// held as possible twins of [txnId].
  final List<int> twins;

  /// Possible twins of [txnId] that this message shows to be payments of their
  /// own.
  final List<int> released;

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

/// The message is a payment of its own. [twins] are counted rows that may be it
/// told by the bank's app under another payee: they are held as its twins.
final class NoMatch extends CrossDecision {
  const NoMatch({this.twins = const []});

  final List<int> twins;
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
/// N's payee is compared with that of R's other app of N's kind (bank app or
/// not) when the two can be compared, else with R's own.
///
/// | | Case | Result |
/// |---|---|---|
/// | T1 | R holds an SMS or email of N's known bank and account, and the payees disagree | N joins another row that fits, else is held as a possible twin; when R's UPI app agrees with N, two counted rows |
/// | T1 | the same two messages, the bank app's alert first | the same: the row of the alert is held, or both count |
/// | T1 | a UPI app agrees with a bank app's held twin within 2 minutes, not with the row it is held beside | it joins the twin, which counts |
/// | T1 | R holds an SMS or email; N names its known bank and account within 15 minutes of that message; no conflict | join |
/// | T1 | else R holds no other app's notification | the rules above |
/// | T1 | else N within 2 minutes of that notification | the T2 rows |
/// | T1 | else R counts and holds no app of N's kind, the message is within 15 minutes, no conflict, and the payee does not disagree or N is no bank app, names a possible contact ([PayeeBook.mayBeContact]) and is within 2 minutes of the message | N is held as a possible twin |
/// | T2 | R holds other apps' notifications; N within 2 minutes; conflict | two counted rows |
/// | T2 | agrees, or cannot tell | join |
/// | T2 | disagrees, no conflict, R counts and holds no app of N's kind | N is held as a possible twin |
/// | T2 | disagrees, no conflict, any other pair, or R has a held twin of N's kind that names another payee | two counted rows |
/// | T2 | over 2 minutes | two counted rows |
/// | T3 | an SMS or email fits several rows of notifications only | a counted row before a held twin; then the same account, an agreeing payee, the same bank, the nearest |
/// | T3 | a held possible twin | joined and counted only when the row it is held beside conflicts with the message; once the user says it looks right it is a counted row like any other |
/// | T4 | that message holds another of those rows as a twin | only when it is [clear] (read for sure, from a listed bank), the user confirmed neither row, one row is a bank app's and the other not, both rows and the message lie within 15 minutes of each other, and the payees do not disagree, or the message agrees with the bank app and came within 2 minutes of the other, which names a possible contact |
/// | T4 | a message that is not [clear] fits several | ambiguous; it holds nothing and relabels no counted row |
/// | T5 | R's SMS, email or statement and N's app are of two known banks, and the payees disagree | two counted rows, whichever came first |
/// | T5 | a bank app's alert with no account and a statement-only row of another bank | join only when agrees |
///
/// A UPI app shows the name in the user's contacts ("Mummy") where the bank
/// writes the legal one, so a name only that app gives is no proof of a second
/// payment. Two apps of one kind that name different payees are.
///
/// A bank app can pay from another bank's account, so an alert naming no
/// account fits any bank [isListedBank] knows; an SMS or email of another bank
/// joins it only when the payees do not disagree. A confirmed twin was held
/// because its payee may be another spelling of the other row's, so there a
/// message that agrees with the other row "cannot tell".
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
  required bool Function(String bank) isListedBank,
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
  // The payee of [c] to compare an app's with: that of its other app of the
  // same kind, when the two can be compared.
  ResolvedPayee toldBy(CrossCandidate c) {
    for (final n in c.notified) {
      if (isBankApp(n.app) != isBankApp(app!)) continue;
      final told = payees.resolve((name: n.name, upi: n.upi));
      if (payees.agrees(incoming, told) != null) return told;
    }
    return payeeOf(c);
  }

  // A notification app shows the name from the user's contacts.
  bool conflicts(CrossCandidate c, {bool? people, ResolvedPayee? held}) =>
      payees.conflict(
        incoming,
        held ?? payeeOf(c),
        people:
            people ??
            !notification &&
                (c.channels.contains(Channel.sms) ||
                    c.channels.contains(Channel.email) ||
                    isStatementOnly(c.channels)),
      );
  bool holdsKind(CrossCandidate c, {required bool bankApp}) =>
      c.notified.any((n) => isBankApp(n.app) == bankApp);
  bool near(DateTime a, DateTime b, Duration window) =>
      a.difference(b).abs() <= window;
  final byId = {for (final c in candidates) c.id: c};
  bool? agrees(CrossCandidate c) {
    final agreed = payees.agrees(incoming, payeeOf(c));
    final beside = c.confirmed ? byId[c.twinOf] : null;
    final spelling =
        agreed == false &&
        beside != null &&
        payees.agrees(incoming, payeeOf(beside)) == true;
    return spelling ? null : agreed;
  }

  bool sameKnownAccount(CrossCandidate c) =>
      !isUnknownBank(own.bank) &&
      !isUnknownBank(c.bank) &&
      sameBank(own.bank, c.bank) &&
      own.accountLast4 != null &&
      c.accountLast4 != null &&
      sameAccount(own.accountLast4, c.accountLast4);
  bool knownOtherBank(CrossCandidate c) =>
      !isUnknownBank(own.bank) &&
      !isUnknownBank(c.bank) &&
      !sameBank(own.bank, c.bank);
  // Whether an app of the wanted kind that told of [c] names, or does not
  // name, the payee of this message.
  bool saidBy(CrossCandidate c, {required bool bankApp, required bool agree}) =>
      c.notified.any(
        (n) =>
            isBankApp(n.app) == bankApp &&
            payees.agrees(
                  incoming,
                  payees.resolve((name: n.name, upi: n.upi)),
                ) ==
                agree,
      );
  // A held alert of a bank app that this UPI app shows to be a payment.
  bool provenBy(CrossCandidate twin, CrossCandidate beside) =>
      app != null &&
      !isBankApp(app) &&
      holdsKind(twin, bankApp: true) &&
      agrees(twin) == true &&
      agrees(beside) == false;

  final byAccount = <CrossCandidate>[];
  final byCard = <CrossCandidate>[];
  final twinned = <CrossCandidate>[];
  final renamed = <CrossCandidate>[];
  var doubt = false;
  for (final c in candidates) {
    // No events: a typed-in entry, which no message describes.
    if (c.channels.isEmpty) continue;
    if (c.twinOf != null && !c.confirmed) {
      final beside = byId[c.twinOf];
      if (beside == null ||
          (notification
              ? !provenBy(c, beside)
              : !clear || !conflicts(beside))) {
        continue;
      }
    }
    final anotherApp = notification && c.channels.contains(channel);
    if (!anotherApp && c.channels.contains(channel) ||
        !_bankFits(own, c, isUnknownBank, isListedBank, sameBank) ||
        !_timeFits(channel, facts.occurredAt, c) ||
        !_referenceFits(facts.reference, c) ||
        _cashAgainstUpi(own, c)) {
      continue;
    }
    // A bank app's alert with no account meeting another bank's message.
    if (knownOtherBank(c) && (own.openBank || c.openBank)) {
      final agreed = agrees(c);
      if (isStatementOnly(c.channels)) {
        if (agreed != true) continue;
      } else if (agreed == false && !(anotherApp && c.messaged.isEmpty)) {
        continue;
      }
    }
    if (!anotherApp) {
      if (conflicts(c)) continue;
      // The bank's app and its message name two payees of one account.
      if (sameKnownAccount(c)) {
        if (notification && c.messaged.isNotEmpty && agrees(c) == false) {
          if (c.counted) twinned.add(c);
          continue;
        }
        if (!notification &&
            c.messaged.isEmpty &&
            saidBy(c, bankApp: true, agree: false)) {
          renamed.add(c);
          continue;
        }
      }
    } else {
      if (app == null || c.notified.any((n) => n.app == app)) continue;
      final atOnce = c.notified.any(
        (n) => near(n.at, facts.occurredAt, twoAppsWindow),
      );
      final vouching = c.messaged.any(
        (m) => near(m.at, facts.occurredAt, notificationWindow),
      );
      final onAccount = vouching && sameKnownAccount(c);
      final disagrees = agrees(c) == false;
      // Another app of this kind, held beside [c], that names another payee:
      // only one of the two can be [c] told again.
      final taken = candidates.any(
        (t) =>
            t.twinOf == c.id &&
            !t.confirmed &&
            holdsKind(t, bankApp: isBankApp(app)) &&
            payees.agrees(incoming, payeeOf(t)) == false,
      );
      final possibleTwin =
          c.counted &&
          !taken &&
          !holdsKind(c, bankApp: isBankApp(app)) &&
          _accountFits(own.accountLast4, c.accountLast4);
      if (onAccount && disagrees && saidBy(c, bankApp: false, agree: true)) {
        // The UPI app of [c] and this alert tell of one payment, the bank's
        // message of another.
        continue;
      }
      if (onAccount && !disagrees && !conflicts(c, people: true)) {
        // Joins on the SMS or email that names the account.
      } else if (!atOnce) {
        // A contact's name beside the bank's own message.
        final contactName =
            !isBankApp(app) &&
            payees.mayBeContact(incoming) &&
            c.messaged.any((m) => near(m.at, facts.occurredAt, twoAppsWindow));
        if (vouching &&
            possibleTwin &&
            !conflicts(c, people: onAccount) &&
            (contactName || onAccount || !disagrees)) {
          twinned.add(c);
        }
        continue;
      } else {
        final held = toldBy(c);
        if (conflicts(c, people: true, held: held)) continue;
        if (payees.agrees(incoming, held) == false) {
          if (possibleTwin) twinned.add(c);
          continue;
        }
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
  // What a UPI app proved to be a payment is the row it tells of.
  final proven = [
    for (final c in fitting)
      if (notification && c.twinOf != null && !c.confirmed) c,
  ];
  if (proven.length == 1) return MergeInto(proven.single.id, promote: true);
  if (fitting.isEmpty) {
    if (twinned.isNotEmpty) {
      return TwinOf(
        _preferred(own, twinned, incoming, payees, sameBank).first.id,
      );
    }
    if (doubt || renamed.isNotEmpty && !clear) return const Ambiguous();
    return NoMatch(
      twins: [
        for (final c in renamed)
          if (c.counted &&
              !c.confirmed &&
              // A UPI app that names the bank app's payee makes it a payment.
              !c.notified.any(
                (n) =>
                    !isBankApp(n.app) &&
                    payees.agrees(
                          payees.resolve((name: n.name, upi: n.upi)),
                          payeeOf(c),
                        ) ==
                        true,
              ))
            c.id,
      ],
    );
  }
  // Held alerts of another bank, to another payee than this message names.
  List<int> releasedBy(CrossCandidate joined) => [
    for (final c in candidates)
      if (!notification &&
          clear &&
          c.twinOf == joined.id &&
          !c.confirmed &&
          knownOtherBank(c) &&
          agrees(c) == false)
        c.id,
  ];
  if (fitting.length == 1) {
    final only = fitting.single;
    return MergeInto(
      only.id,
      promote: !only.counted && only.twinOf != null,
      released: releasedBy(only),
    );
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
      if (c.counted) c,
  ];
  final sorted = _preferred(
    own,
    counted.isEmpty ? fitting : counted,
    incoming,
    payees,
    sameBank,
  );
  final chosen = sorted.first;
  // A contact's name beside the bank app this message agrees with.
  bool contactName(CrossCandidate c) =>
      holdsKind(chosen, bankApp: true) &&
      agrees(chosen) == true &&
      payees.mayBeContact(payeeOf(c)) &&
      near(c.occurredAt, facts.occurredAt, twoAppsWindow);
  bool told(CrossCandidate c) =>
      chosen.counted &&
      c.counted &&
      !chosen.confirmed &&
      !c.confirmed &&
      holdsKind(c, bankApp: true) != holdsKind(chosen, bankApp: true) &&
      (payees.agrees(payeeOf(c), payeeOf(chosen)) != false || contactName(c)) &&
      !payees.conflict(payeeOf(c), payeeOf(chosen)) &&
      _referenceFits(c.reference, chosen) &&
      near(c.occurredAt, chosen.occurredAt, notificationWindow) &&
      near(c.occurredAt, facts.occurredAt, notificationWindow) &&
      near(chosen.occurredAt, facts.occurredAt, notificationWindow);
  return MergeInto(
    chosen.id,
    twins: [
      for (final c in sorted.skip(1))
        if (told(c)) c.id,
    ],
    released: releasedBy(chosen),
    promote: !chosen.counted && chosen.twinOf != null,
  );
}

/// [rows] in the order a message of [own] takes them: the same account, then
/// an agreeing payee, then the same bank, then the nearest in time.
List<CrossCandidate> _preferred(
  CrossCandidate own,
  List<CrossCandidate> rows,
  ResolvedPayee incoming,
  PayeeBook payees,
  bool Function(String, String) sameBank,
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
    return (account ? 0 : 4) +
        (payee == true ? 0 : 2) +
        (sameBank(own.bank, c.bank) ? 0 : 1);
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
  bool Function(String) isListedBank,
  bool Function(String, String) sameBank,
) =>
    incoming.bank == c.bank ||
    (incoming.openBank || c.openBank) &&
        (isStatementOnly(c.channels) ||
            isListedBank(incoming.bank) && isListedBank(c.bank)) ||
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

/// Whether [a] and [b] are references of one kind every channel shares, and
/// differ: two payments, not one.
bool referencesClash(String a, String b) =>
    a.toUpperCase() != b.toUpperCase() &&
    _sharedReferenceKinds.any((kind) => kind.hasMatch(a) && kind.hasMatch(b));

/// Two different references of one kind are two payments. A statement row is
/// on a day only, so a daily same-amount payment could otherwise join the
/// wrong day: there any two different references are two payments.
bool _referenceFits(String? incoming, CrossCandidate c) {
  final held = c.reference;
  if (incoming == null || incoming.isEmpty) return true;
  if (held == null || held.isEmpty) return true;
  if (incoming.toUpperCase() == held.toUpperCase()) return true;
  return !isStatementOnly(c.channels) && !referencesClash(incoming, held);
}
