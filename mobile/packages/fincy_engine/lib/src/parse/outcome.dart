import '../domain/transaction.dart';
import 'bundle.dart';

enum NonFinancialKind {
  notBankSender,
  otp,
  loanAd,
  promo,
  reminder,
  balanceOnly,
  notCompleted,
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
  const Parsed(
    this.facts,
    this.stamp, {
    this.kind = TemplateKind.payment,
    this.companion = false,
    this.doubted = false,
    this.unclear = false,
  });

  final TransactionFacts facts;
  final ParserStamp stamp;
  final TemplateKind kind;
  final bool companion;

  /// The message says the money may not have moved: its row waits for the
  /// user.
  final bool doubted;

  /// A generic reading of a `strict` source that is not plainly one completed
  /// alert: its row waits for the user, until a clear message joins it.
  final bool unclear;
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
