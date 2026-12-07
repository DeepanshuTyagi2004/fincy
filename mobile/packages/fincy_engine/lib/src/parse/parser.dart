import 'package:meta/meta.dart';

import '../domain/counterparty.dart';
import '../domain/money.dart';
import '../domain/time.dart';
import '../domain/transaction.dart';
import '../ingest/incoming_sms.dart';
import 'banks.dart';
import 'bundle.dart';
import 'outcome.dart';
import 'safety.dart';

/// Turns one SMS into a [ParseOutcome]. Pure: same input, same outcome.
final class Parser {
  Parser(this._bundle)
    : _bySender = {
        for (final b in _bundle.banks)
          for (final s in b.senders) s: b,
      };

  final ParserBundle _bundle;
  final Map<String, BankInfo> _bySender;

  /// The upper-case bank code of [sender] (`HDFCBK` for `AD-HDFCBK` or
  /// `ADHDFCBKS`), or null if [sender] is not a bank sender or its code is not
  /// in the bank list. A `bankSender` pattern with no capture group never
  /// matches a bank.
  String? senderCode(String sender) {
    final match = _bundle.bankSender.firstMatch(sender);
    if (match == null || match.groupCount < 1) return null;
    final raw = match.group(1)?.toUpperCase();
    return raw == null ? null : resolveBankCode(raw, _bySender);
  }

  /// The bank [sender] belongs to, or null if unknown.
  @internal
  BankInfo? bankForSender(String sender) {
    final code = senderCode(sender);
    return code == null ? null : _bySender[code];
  }

  ParseOutcome parse(IncomingSms sms) {
    final code = senderCode(sms.sender);
    if (code == null) {
      return const NonFinancial(NonFinancialKind.notBankSender);
    }
    final text = sms.body.reveal();
    if (_matchesAny(_bundle.otp, text)) {
      return const NonFinancial(NonFinancialKind.otp);
    }
    if (!_refundOrReversal.hasMatch(text) &&
        _matchesAny(_bundle.notCompleted, text)) {
      return const NonFinancial(NonFinancialKind.notCompleted);
    }
    if (_bundle.transactionVerb.hasMatch(text)) {
      return _matchTemplates(code, sms.receivedAt, text);
    }
    return NonFinancial(_nonTransactionKind(text));
  }

  ParseOutcome _matchTemplates(String code, DateTime receivedAt, String text) {
    final normalised = text.replaceAll('\r\n', '\n');
    for (final template in _bundle.templates) {
      if (!template.senders.contains(code)) continue;
      final match = template.pattern.firstMatch(normalised);
      if (match != null) {
        return _extract(template, match, receivedAt, normalised);
      }
    }
    return const Unknown(UnknownReason.noTemplate);
  }

  ParseOutcome _extract(
    BankTemplate template,
    RegExpMatch match,
    DateTime receivedAt,
    String text,
  ) {
    final stamp = ParserStamp(_bundle.version, template.id, template.rev);
    String? group(String name) =>
        template.groups.contains(name) ? match.namedGroup(name) : null;

    final amount = Paise.tryParseRupees(group('amount') ?? '');
    if (amount == null || amount.value <= 0) {
      return Rejected(RejectReason.invalidAmount, stamp);
    }
    // Task 4 routes a failed check to the fallback parser.
    if (!passesSafety(template, amount, text)) {
      return const Unknown(UnknownReason.noTemplate);
    }
    final occurredAt = template.hasDate ? _istInstant(group) : receivedAt;
    if (occurredAt == null) return Rejected(RejectReason.invalidDate, stamp);

    final account = group('account');
    final counterparty = group('counterparty');
    final upi = group('upi');
    return Parsed(
      TransactionFacts(
        amount: amount,
        direction: template.direction,
        occurredAt: occurredAt,
        bank: template.bank,
        method: template.method,
        accountLast4: account == null || account.length <= 4
            ? account
            : account.substring(account.length - 4),
        counterparty: counterparty == null
            ? null
            : CounterpartyName.tryFrom(counterparty),
        upiId: upi == null ? null : UpiId.tryParse(upi),
        reference: group('ref'),
      ),
      stamp,
      kind: template.kind,
      companion: template.companion,
    );
  }

  /// The IST date and time groups as a UTC instant; null if out of range.
  DateTime? _istInstant(String? Function(String) group) {
    // tryParse: a `\d+` group can overflow an int or be absent.
    int? value(String name) => int.tryParse(group(name) ?? '');
    final (rawYear, month, day) = (value('year'), value('month'), value('day'));
    final (hour, minute, second) = (
      value('hour'),
      value('minute'),
      value('second'),
    );
    if (rawYear == null ||
        month == null ||
        day == null ||
        hour == null ||
        minute == null ||
        second == null) {
      return null;
    }
    final year = rawYear < 100 ? 2000 + rawYear : rawYear;
    final inRange =
        year <= 9999 &&
        month >= 1 &&
        month <= 12 &&
        day >= 1 &&
        day <= DateTime.utc(year, month + 1, 0).day &&
        hour <= 23 &&
        minute <= 59 &&
        second <= 59;
    if (!inRange) return null;
    return istToUtc(
      year: year,
      month: month,
      day: day,
      hour: hour,
      minute: minute,
      second: second,
    );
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

/// A refund or reversal credit may mention the failed payment it undoes; it is
/// real money, so it must not be classed as not completed.
final _refundOrReversal = RegExp(
  r'\b(?:refund(?:ed)?|reversed|reversal|credited back)\b',
  caseSensitive: false,
);

bool _matchesAny(List<RegExp> patterns, String text) =>
    patterns.any((p) => p.hasMatch(text));
