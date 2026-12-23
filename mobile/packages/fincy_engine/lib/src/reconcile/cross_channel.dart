import '../domain/accounts.dart';
import '../domain/transaction.dart';
import '../ingest/channel.dart';
import 'payee.dart';

/// How far apart an email and the payment's other message can be.
const emailWindow = Duration(hours: 6);

/// How far apart a notification and the payment's other message can be.
const notificationWindow = Duration(minutes: 15);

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
    this.cardOrCash = false,
  });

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

  /// A message of it named a debit card or told of cash.
  final bool cardOrCash;
}

/// Whether two readings of one amount at one bank may be one payment, by the
/// endings they name. Different endings are two accounts, unless either side
/// is a debit card or cash reading ([cardOrCash]): one message may name the
/// card and the other the account.
bool mayBeOneAccount(String? a, String? b, {required bool cardOrCash}) =>
    cardOrCash || a == null || b == null || sameAccount(a, b);

/// What to do with a message that has no reference match.
sealed class CrossDecision {
  const CrossDecision();
}

final class MergeInto extends CrossDecision {
  const MergeInto(this.txnId);

  final int txnId;
}

/// Two or more transactions fit: the message gets its own row, marked unsure.
final class Ambiguous extends CrossDecision {
  const Ambiguous();
}

final class NoMatch extends CrossDecision {
  const NoMatch();
}

/// Decides whether [facts], read from [channel], describe one of
/// [candidates]. [candidates] already have the same amount and direction. A
/// candidate counts when it holds no event of [channel] yet, its bank and
/// account are compatible (equal, or one side unknown or missing), it is
/// inside a window of one of its channel pairings, and its payee does not
/// confidently conflict with the message's ([PayeeBook.conflict]: a different
/// payment of the same amount is no fit). Exactly one fits: merge.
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
/// only when nothing fits by account.
CrossDecision matchAcrossChannels({
  required TransactionFacts facts,
  required Channel channel,
  required List<CrossCandidate> candidates,
  required bool Function(String bank) isUnknownBank,
  required bool Function(String a, String b) sameBank,
  required PayeeBook payees,
  bool debitCard = false,
  bool cardOrCash = false,
}) {
  if (facts.direction == Direction.unknown) return const NoMatch();
  final incoming = payees.resolve((
    name: facts.counterparty?.value,
    upi: facts.upiId?.value,
  ));
  final byAccount = <CrossCandidate>[];
  final byCard = <CrossCandidate>[];
  var doubt = false;
  for (final c in candidates) {
    // No events: a typed-in entry, which no message describes.
    if (c.channels.isEmpty ||
        c.channels.contains(channel) ||
        !_bankFits(facts.bank, c, isUnknownBank, sameBank) ||
        !_timeFits(channel, facts.occurredAt, c) ||
        !_referenceFits(facts.reference, c) ||
        payees.conflict(
          incoming,
          payees.resolve((name: c.counterparty, upi: c.upiId)),
          // A notification app shows the name from the user's contacts.
          people:
              channel != Channel.notification &&
              (c.channels.contains(Channel.sms) ||
                  c.channels.contains(Channel.email) ||
                  isStatementOnly(c.channels)),
        )) {
      continue;
    }
    if (_accountFits(facts.accountLast4, c.accountLast4)) {
      byAccount.add(c);
    } else if (debitCard &&
        isStatementOnly(c.channels) &&
        sameBank(facts.bank, c.bank)) {
      byCard.add(c);
    } else if (mayBeOneAccount(
          facts.accountLast4,
          c.accountLast4,
          cardOrCash: cardOrCash || c.cardOrCash,
        ) &&
        (facts.bank == c.bank || sameBank(facts.bank, c.bank))) {
      // Perhaps this payment under its card's ending: not joined, not
      // counted twice.
      doubt = true;
    }
  }
  final fitting = byAccount.isEmpty ? byCard : byAccount;
  return switch (fitting.length) {
    0 => doubt ? const Ambiguous() : const NoMatch(),
    1 => MergeInto(fitting.single.id),
    _ => const Ambiguous(),
  };
}

bool _bankFits(
  String incoming,
  CrossCandidate c,
  bool Function(String) isUnknownBank,
  bool Function(String, String) sameBank,
) =>
    incoming == c.bank ||
    isUnknownBank(incoming) ||
    isUnknownBank(c.bank) ||
    isStatementOnly(c.channels) && sameBank(incoming, c.bank);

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
