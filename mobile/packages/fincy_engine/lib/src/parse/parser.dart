import 'package:meta/meta.dart';

import '../domain/counterparty.dart';
import '../domain/money.dart';
import '../domain/time.dart';
import '../domain/transaction.dart';
import '../ingest/incoming_sms.dart';
import 'banks.dart';
import 'bundle.dart';
import 'generic.dart';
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
  late final Set<String> _companionIds = {
    for (final t in _bundle.templates)
      if (t.companion) t.id,
  };

  /// The upper-case bank code of [sender] (`HDFCBK` for `AD-HDFCBK` or
  /// `ADHDFCBKS`), or null if [sender] is not a bank sender or its code is not
  /// in the bank list. A `bankSender` pattern with no capture group never
  /// matches a bank.
  String? senderCode(String sender) {
    final raw = _rawCode(sender);
    return raw == null ? null : resolveBankCode(raw, _bySender);
  }

  /// The code an event is filed under: [senderCode], or the raw code of an
  /// unlisted sender read by the generic fallback (#85).
  @internal
  String? eventSenderCode(String sender) =>
      senderCode(sender) ?? _rawCode(sender);

  /// The upper-case code the `bankSender` pattern captures, listed or not.
  String? _rawCode(String sender) {
    final match = _bundle.bankSender.firstMatch(sender);
    if (match == null || match.groupCount < 1) return null;
    return match.group(1)?.toUpperCase();
  }

  /// The bank [sender] belongs to, or null if unknown.
  @internal
  BankInfo? bankForSender(String sender) {
    final code = senderCode(sender);
    return code == null ? null : _bySender[code];
  }

  /// True when [templateId] names a companion template (a short SMS that
  /// repeats a payment a detailed SMS describes).
  @internal
  bool isCompanionTemplate(String templateId) =>
      _companionIds.contains(templateId);

  /// True when [text] reads like a money movement.
  @internal
  bool hasTransactionVerb(String text) =>
      _bundle.transactionVerb.hasMatch(text);

  ParseOutcome parse(IncomingSms sms) {
    final code = senderCode(sms.sender);
    final text = sms.body.reveal();
    // An unlisted sender is read only when the body clearly moves money (#85).
    final unlisted = code == null ? _rawCode(sms.sender) : null;
    if (code == null &&
        (unlisted == null ||
            !_bundle.transactionVerb.hasMatch(text) ||
            !hasAccountMask(text))) {
      return const NonFinancial(NonFinancialKind.notBankSender);
    }
    if (_matchesAny(_bundle.otp, text)) {
      return const NonFinancial(NonFinancialKind.otp);
    }
    if (!_refundOrReversal.hasMatch(text) &&
        _matchesAny(_bundle.notCompleted, text)) {
      return const NonFinancial(NonFinancialKind.notCompleted);
    }
    if (_bundle.transactionVerb.hasMatch(text)) {
      return code == null
          ? _readFallback(unlisted!, sms.receivedAt, text)
          : _matchTemplates(code, sms.receivedAt, text);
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
    return _readFallback(_bankNameOf(code), receivedAt, text);
  }

  /// The bank string [code]'s templates use, so generic and template rows
  /// match on (bank, account); the institution's name if it has no template.
  String _bankNameOf(String code) {
    for (final t in _bundle.templates) {
      if (t.senders.contains(code)) return t.bank;
    }
    return _bySender[code]!.name;
  }

  /// The generic reading (#85), for text no template read safely. Promotional,
  /// reminder and not-completed text is never read as a payment.
  ParseOutcome _readFallback(String bank, DateTime receivedAt, String text) {
    final promo = _promoKind(text);
    if (promo != null) return NonFinancial(promo);
    final facts =
        _matchesAny(_bundle.notCompleted, text) || _unsure.hasMatch(text)
        ? null
        : readGeneric(text, bank: bank, receivedAt: receivedAt);
    return facts == null
        ? const Unknown(UnknownReason.noTemplate)
        : Parsed(facts, ParserStamp(_bundle.version, genericTemplateId, 1));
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
    if (!passesSafety(template, amount, text)) {
      return _readFallback(template.bank, receivedAt, text);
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

  NonFinancialKind? _promoKind(String text) {
    if (_matchesAny(_bundle.loanAd, text)) return NonFinancialKind.loanAd;
    if (_matchesAny(_bundle.promo, text)) return NonFinancialKind.promo;
    if (_matchesAny(_bundle.reminder, text)) return NonFinancialKind.reminder;
    return null;
  }

  NonFinancialKind _nonTransactionKind(String text) {
    final promo = _promoKind(text);
    if (promo != null) return promo;
    if (_matchesAny(_bundle.balanceOnly, text)) {
      return NonFinancialKind.balanceOnly;
    }
    return NonFinancialKind.other;
  }
}

/// Future, unsuccessful, held or reversed wording. Templates are unaffected;
/// only the generic fallback refuses text that matches (#85).
final _unsure = RegExp(
  r'\bto be (?:debited|credited)\b|\b(?:shall|would|will) be (?:debited|credited)\b'
  r'|\bscheduled\b|\bunsuccessful\b|\bnot successful\b|\bcould not\b'
  r'|\bunable to\b|\binsufficient\b|\brevers(?:ed|al)\b|\bpending\b'
  r'|\bon hold\b|\bblocked\b',
  caseSensitive: false,
);

/// A refund or reversal credit may mention the failed payment it undoes; it is
/// real money, so it must not be classed as not completed.
final _refundOrReversal = RegExp(
  r'\b(?:refund(?:ed)?|reversed|reversal|credited back)\b',
  caseSensitive: false,
);

bool _matchesAny(List<RegExp> patterns, String text) =>
    patterns.any((p) => p.hasMatch(text));
