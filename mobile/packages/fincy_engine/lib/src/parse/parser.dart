import '../ingest/incoming_sms.dart';
import 'bundle.dart';
import 'outcome.dart';

/// Turns one SMS into a [ParseOutcome]. Pure: same input, same outcome.
final class Parser {
  Parser(this._bundle);

  final ParserBundle _bundle;

  ParseOutcome parse(IncomingSms sms) {
    if (!_bundle.bankSender.hasMatch(sms.sender)) {
      return const NonFinancial(NonFinancialKind.notBankSender);
    }
    final text = sms.body.reveal();
    if (_matchesAny(_bundle.otp, text)) {
      return const NonFinancial(NonFinancialKind.otp);
    }
    if (_bundle.transactionVerb.hasMatch(text)) {
      // Bank templates arrive in Task 4.
      return const Unknown(UnknownReason.noTemplate);
    }
    return NonFinancial(_nonTransactionKind(text));
  }

  NonFinancialKind _nonTransactionKind(String text) {
    if (_matchesAny(_bundle.loanAd, text)) return NonFinancialKind.loanAd;
    if (_matchesAny(_bundle.promo, text)) return NonFinancialKind.promo;
    if (_matchesAny(_bundle.reminder, text)) return NonFinancialKind.reminder;
    if (_matchesAny(_bundle.balanceOnly, text)) {
      return NonFinancialKind.balanceOnly;
    }
    return NonFinancialKind.other;
  }
}

bool _matchesAny(List<RegExp> patterns, String text) =>
    patterns.any((p) => p.hasMatch(text));
