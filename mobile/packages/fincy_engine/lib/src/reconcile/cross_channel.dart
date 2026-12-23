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
  const MergeInto(this.txnId, {this.twins = const []});

  final int txnId;

  /// Rows other apps' notifications made that this message fits as well: most
  /// likely the same payment told again, so they are held, not counted twice.
  final List<int> twins;
}

/// Two or more transactions fit: the message gets its own row, marked unsure.
final class Ambiguous extends CrossDecision {
  const Ambiguous();
}

final class NoMatch extends CrossDecision {
  const NoMatch();
}

/// Decides whether [facts], read from [channel] (a notification of the package
/// [app]), describe one of [candidates]. [candidates] already have the same amount and direction. A
/// candidate counts when it holds no event of [channel] yet (but for
/// notifications of other apps, within [twoAppsWindow] or beside an SMS or
/// email of the row), its bank and
/// account are compatible (equal, or one side unknown or missing), it is
/// inside a window of one of its channel pairings, and its payee does not
/// confidently conflict with the message's ([PayeeBook.conflict]: a different
/// payment of the same amount is no fit). Where only that they are two apps,
/// or a bank app's unknown bank, lets them join, two payees named must also
/// agree ([PayeeBook.agrees]). Exactly one fits: merge. An SMS or email that
/// fits several rows of different apps' notifications takes the nearest and
/// has the others held.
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
  required PayeeBook payees,
  String? app,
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
  final byAccount = <CrossCandidate>[];
  final byCard = <CrossCandidate>[];
  var doubt = false;
  for (final c in candidates) {
    final twoApps =
        channel == Channel.notification && c.channels.contains(channel);
    // No events: a typed-in entry, which no message describes.
    if (c.channels.isEmpty ||
        (twoApps
            ? !_anotherApp(app, facts.occurredAt, c)
            : c.channels.contains(channel)) ||
        !_bankFits(own, c, isUnknownBank, sameBank) ||
        // Two apps, or a bank app's alert meeting another bank's message.
        (twoApps ||
                (own.openBank || c.openBank) &&
                    !isUnknownBank(own.bank) &&
                    !isUnknownBank(c.bank) &&
                    !sameBank(own.bank, c.bank)) &&
            payees.agrees(
                  incoming,
                  payees.resolve((name: c.counterparty, upi: c.upiId)),
                ) ==
                false ||
        !_timeFits(channel, facts.occurredAt, c) ||
        !_referenceFits(facts.reference, c) ||
        _cashAgainstUpi(own, c) ||
        payees.conflict(
          incoming,
          payees.resolve((name: c.counterparty, upi: c.upiId)),
          // A notification app shows the name from the user's contacts. Two
          // apps still tell two people apart: a second payment is as likely.
          people:
              twoApps ||
              channel != Channel.notification &&
                  (c.channels.contains(Channel.sms) ||
                      c.channels.contains(Channel.email) ||
                      isStatementOnly(c.channels)),
        )) {
      continue;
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
  return switch (fitting.length) {
    0 => doubt ? const Ambiguous() : const NoMatch(),
    1 => MergeInto(fitting.single.id),
    _ when _toldByApps(channel, fitting, payees) => _nearest(
      facts.occurredAt,
      fitting,
    ),
    _ => const Ambiguous(),
  };
}

/// Whether [rows], which one message of [channel] fits, may all be its payment
/// as different apps told it: an SMS or email, rows of notifications only, no
/// app twice, and no two payees that differ.
bool _toldByApps(Channel channel, List<CrossCandidate> rows, PayeeBook payees) {
  if (channel != Channel.sms && channel != Channel.email) return false;
  final apps = <String>{};
  final named = <ResolvedPayee>[];
  for (final row in rows) {
    if (row.channels.any((c) => c != Channel.notification)) return false;
    final own = {for (final n in row.notified) n.app};
    if (own.any(apps.contains)) return false;
    apps.addAll(own);
    final payee = payees.resolve((name: row.counterparty, upi: row.upiId));
    if (named.any((other) => payees.agrees(payee, other) == false)) {
      return false;
    }
    named.add(payee);
  }
  return true;
}

/// Joins the row nearest [at]; the others are its twins.
MergeInto _nearest(DateTime at, List<CrossCandidate> rows) {
  Duration gap(CrossCandidate c) => c.occurredAt.difference(at).abs();
  final sorted = [...rows]..sort((a, b) => gap(a).compareTo(gap(b)));
  return MergeInto(
    sorted.first.id,
    twins: [for (final c in sorted.skip(1)) c.id],
  );
}

/// Whether a notification of [app] may tell of the payment other apps'
/// notifications made [c] of: two from one app are two payments. Another app
/// posts it at once, unless an SMS or email of the row vouches for the payment:
/// then the usual window to that message holds.
bool _anotherApp(String? app, DateTime at, CrossCandidate c) =>
    app != null &&
    c.notified.every((n) => n.app != app) &&
    (c.notified.any((n) => n.at.difference(at).abs() <= twoAppsWindow) ||
        c.messaged.any(
          (m) => withinWindow(Channel.notification, {
            m.channel,
          }, m.at.difference(at).abs()),
        ));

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
