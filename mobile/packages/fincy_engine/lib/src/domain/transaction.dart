import 'counterparty.dart';
import 'money.dart';

enum Direction { debit, credit, unknown }

enum LedgerClass {
  spend,
  income,
  needsReview,
  transfer,

  /// Part of a clubbed linked-payment group: the group's anchor carries the
  /// net, so the row is out of every total. A group that nets to zero is
  /// `grouped` on its anchor too.
  grouped,
}

enum PaymentMethod { upi, card, other }

LedgerClass ledgerClassOf(Direction d) => switch (d) {
  Direction.debit => LedgerClass.spend,
  Direction.credit => LedgerClass.income,
  Direction.unknown => LedgerClass.needsReview,
};

/// Signed effect on the ledger: spend is negative, income positive.
Paise ledgerEffectOf(LedgerClass c, Paise amount) => switch (c) {
  LedgerClass.spend => Paise(-amount.value),
  LedgerClass.income => amount,
  LedgerClass.needsReview ||
  LedgerClass.transfer ||
  LedgerClass.grouped => const Paise(0),
};

/// What a credit's own wording says it is. A derived fact: the parser keeps
/// this one word, never the text it came from.
enum CreditHint { refund, interest, cashback, salary, dividend }

/// What the parser extracted from one message. Holds no message text.
final class TransactionFacts {
  TransactionFacts({
    required this.amount,
    required this.direction,
    required this.occurredAt,
    required this.bank,
    required this.method,
    this.accountLast4,
    this.counterparty,
    this.upiId,
    this.reference,
    this.creditHint,
    this.balance,
  });

  final Paise amount;
  final Direction direction;
  final DateTime occurredAt;
  final String bank;
  final String? accountLast4;
  final CounterpartyName? counterparty;
  final UpiId? upiId;
  final String? reference;
  final PaymentMethod method;

  /// Set for a credit whose wording names what it is.
  final CreditHint? creditHint;

  /// The available balance the message quotes for [accountLast4]; null when it
  /// quotes none or names no account.
  final Paise? balance;

  /// These facts with [balance] set.
  TransactionFacts withBalance(Paise? balance) => TransactionFacts(
    amount: amount,
    direction: direction,
    occurredAt: occurredAt,
    bank: bank,
    method: method,
    accountLast4: accountLast4,
    counterparty: counterparty,
    upiId: upiId,
    reference: reference,
    creditHint: creditHint,
    balance: balance,
  );
}
