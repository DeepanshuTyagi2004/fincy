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
}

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
CrossDecision matchAcrossChannels({
  required TransactionFacts facts,
  required Channel channel,
  required List<CrossCandidate> candidates,
  required bool Function(String bank) isUnknownBank,
  required PayeeBook payees,
}) {
  if (facts.direction == Direction.unknown) return const NoMatch();
  final incoming = payees.resolve((
    name: facts.counterparty?.value,
    upi: facts.upiId?.value,
  ));
  final fitting = [
    for (final c in candidates)
      // No events: a typed-in entry, which no message describes.
      if (c.channels.isNotEmpty &&
          !c.channels.contains(channel) &&
          _bankFits(facts.bank, c.bank, isUnknownBank) &&
          _accountFits(facts.accountLast4, c.accountLast4) &&
          withinWindow(
            channel,
            c.channels,
            c.occurredAt.difference(facts.occurredAt).abs(),
          ) &&
          !payees.conflict(
            incoming,
            payees.resolve((name: c.counterparty, upi: c.upiId)),
            // A notification app shows the name from the user's contacts.
            people:
                channel != Channel.notification &&
                (c.channels.contains(Channel.sms) ||
                    c.channels.contains(Channel.email)),
          ))
        c,
  ];
  return switch (fitting.length) {
    0 => const NoMatch(),
    1 => MergeInto(fitting.single.id),
    _ => const Ambiguous(),
  };
}

bool _bankFits(String a, String b, bool Function(String) isUnknownBank) =>
    a == b || isUnknownBank(a) || isUnknownBank(b);

bool _accountFits(String? a, String? b) =>
    a == null || b == null || sameAccount(a, b);
