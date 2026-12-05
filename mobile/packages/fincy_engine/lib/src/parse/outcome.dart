import '../domain/transaction.dart';

enum NonFinancialKind {
  notBankSender,
  otp,
  loanAd,
  promo,
  reminder,
  balanceOnly,
  other,
}

enum RejectReason { invalidAmount, invalidDate }

enum UnknownReason { noTemplate }

/// Which bundle and template produced a result, so a later bundle fix can
/// re-parse exactly the affected messages.
final class ParserStamp {
  const ParserStamp(this.bundleVersion, this.templateId, this.templateRev);

  final int bundleVersion;
  final String templateId;
  final int templateRev;
}

/// What the parser made of one SMS.
sealed class ParseOutcome {
  const ParseOutcome();
}

final class Parsed extends ParseOutcome {
  const Parsed(this.facts, this.stamp);

  final TransactionFacts facts;
  final ParserStamp stamp;
}

final class NonFinancial extends ParseOutcome {
  const NonFinancial(this.kind);

  final NonFinancialKind kind;
}

final class Rejected extends ParseOutcome {
  const Rejected(this.reason, this.stamp);

  final RejectReason reason;
  final ParserStamp stamp;
}

final class Unknown extends ParseOutcome {
  const Unknown(this.reason);

  final UnknownReason reason;
}
