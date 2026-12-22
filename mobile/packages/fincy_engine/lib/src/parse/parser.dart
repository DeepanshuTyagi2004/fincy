import 'package:meta/meta.dart';

import '../domain/counterparty.dart';
import '../domain/money.dart';
import '../domain/time.dart';
import '../domain/transaction.dart';
import '../ingest/channel.dart';
import '../ingest/incoming_email.dart';
import '../ingest/incoming_notification.dart';
import '../ingest/incoming_sms.dart';
import 'banks.dart';
import 'bundle.dart';
import 'credit_hint.dart';
import 'generic.dart';
import 'outcome.dart';
import 'safety.dart';

/// The `bank` of a payment read from an email whose sender names no bank.
const unknownEmailBank = 'Email';

/// Turns one message into a [ParseOutcome]. Pure: same input, same outcome.
final class Parser {
  Parser(this._bundle)
    : _bySender = {
        for (final b in _bundle.banks)
          for (final s in b.senders) s: b,
      },
      _byId = {for (final b in _bundle.banks) b.id: b},
      _byPackage = {for (final a in _bundle.notificationApps) a.package: a},
      _unknownBanks = {
        unknownEmailBank,
        for (final a in _bundle.notificationApps)
          if (a.bank == null) a.name,
      };

  final ParserBundle _bundle;

  /// The bundle this parser reads with.
  ParserBundle get bundle => _bundle;
  final Map<String, BankInfo> _bySender;
  final Map<String, BankInfo> _byId;
  final Map<String, NotificationApp> _byPackage;
  final Set<String> _unknownBanks;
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

  ParseOutcome parse(IncomingSms sms) {
    final code = senderCode(sms.sender);
    final text = sms.body.reveal();
    // An unlisted sender is read only when the body clearly moves money (#85).
    final unlisted = code == null ? _rawCode(sms.sender) : null;
    if (code == null &&
        (unlisted == null || !_hasMoneyWord(text) || !hasAccountMask(text))) {
      return const NonFinancial(NonFinancialKind.notBankSender);
    }
    return _read(
      Channel.sms,
      text,
      sms.receivedAt,
      codes: code == null ? const {} : {code},
      bank: code == null ? unlisted! : _bankNameOf(code),
    );
  }

  /// The bank an email from [from] belongs to, or null when the address is
  /// neither a bundled bank sender nor one of [userSenders] (address to bank
  /// id, null id for a sender with no bank).
  @internal
  EmailSender? emailSender(String from, Map<String, String?> userSenders) {
    final address = from.trim().toLowerCase();
    for (final b in _bundle.banks) {
      for (final s in b.emailSenders) {
        if (address == s || (s.startsWith('@') && address.endsWith(s))) {
          return EmailSender(b);
        }
      }
    }
    if (!userSenders.containsKey(address)) return null;
    return EmailSender(_byId[userSenders[address]]);
  }

  /// Parses an email already matched to [sender] by [emailSender].
  ParseOutcome parseEmail(IncomingEmail email, EmailSender sender) {
    final bank = sender.bank;
    return _read(
      Channel.email,
      '${email.subject.reveal()}\n${email.body.reveal()}',
      email.receivedAt,
      codes: bank == null ? const {} : bank.senders.toSet(),
      bank: bank == null ? unknownEmailBank : _bankNameOf(bank.senders.first),
    );
  }

  /// The app a notification from [package] comes from, or null when Fincy
  /// does not read that package.
  @internal
  NotificationApp? notificationApp(String package) => _byPackage[package];

  /// Parses a notification already matched to [app].
  ParseOutcome parseNotification(IncomingNotification n, NotificationApp app) {
    final bank = app.bank == null ? null : _byId[app.bank];
    return _read(
      Channel.notification,
      '${n.title.reveal()}\n${n.text.reveal()}',
      n.postedAt,
      codes: {app.app.toUpperCase(), if (bank != null) ...bank.senders},
      bank: bank == null ? app.name : _bankNameOf(bank.senders.first),
    );
  }

  /// Every name a payment of a bank carries on its row, to the bank's id:
  /// the institution's name, the name of each of its senders' templates
  /// (SBI's UPI alerts say "SBI", its ATM alerts "State Bank of India"), and
  /// the name [rowNameOf] gives.
  late final Map<String, String> _bankIdByName = {
    for (final b in _bundle.banks) b.name: b.id,
    for (final t in _bundle.templates)
      for (final s in t.senders)
        if (_bySender[s] case final b?) t.bank: b.id,
    for (final b in _bundle.banks) rowNameOf(b): b.id,
  };

  /// Whether the row names [a] and [b] are one bank: equal ignoring case, or
  /// two names of one listed bank.
  @internal
  bool sameBank(String a, String b) {
    if (a.toLowerCase() == b.toLowerCase()) return true;
    final id = _bankIdByName[a];
    return id != null && id == _bankIdByName[b];
  }

  /// True for a `bank` value that names no bank (an app or an email with no
  /// bank behind it): any bank fits it when messages are merged.
  @internal
  bool isUnknownBank(String bank) => _unknownBanks.contains(bank);

  /// What [_readFacts] makes of the message, with the balance it quotes for
  /// the account it names. The one place a balance is set, for every channel
  /// and for templates and the generic reader alike.
  ParseOutcome _read(
    Channel channel,
    String text,
    DateTime receivedAt, {
    required Set<String> codes,
    required String bank,
  }) {
    final outcome = _readFacts(
      channel,
      text,
      receivedAt,
      codes: codes,
      bank: bank,
    );
    if (outcome is! Parsed || outcome.facts.accountLast4 == null) {
      return outcome;
    }
    // A card's own number is not the account's: a debit card and its account
    // would count as two accounts, and a card bill is no account balance.
    if (outcome.kind == TemplateKind.cardPayment ||
        outcome.facts.method == PaymentMethod.card) {
      return outcome;
    }
    final balance = storedBalanceIn(text);
    if (balance == null) return outcome;
    return Parsed(
      outcome.facts.withBalance(balance),
      outcome.stamp,
      kind: outcome.kind,
      companion: outcome.companion,
    );
  }

  ParseOutcome _readFacts(
    Channel channel,
    String text,
    DateTime receivedAt, {
    required Set<String> codes,
    required String bank,
  }) {
    if (_matchesAny(_bundle.otp, text)) {
      return const NonFinancial(NonFinancialKind.otp);
    }
    if (!_refundOrReversal.hasMatch(text) &&
        _matchesAny(_bundle.notCompleted, text)) {
      return const NonFinancial(NonFinancialKind.notCompleted);
    }
    // A money word is enough for an email or a notification. An SMS must also
    // quote an amount that is not just the balance: a bank sender, a money
    // word and a payment amount make a transaction, whatever the bank's
    // wording, and the generic reader is its safety net.
    final hasVerb =
        _hasMoneyWord(text) &&
        (channel != Channel.sms || !balanceIsOnlyAmount(text));
    // An SMS template is only tried on money wording. A notification or an
    // email template is specific enough to stand without it ("Paid ₹40 to X").
    if (!hasVerb && channel == Channel.sms) {
      return NonFinancial(_nonTransactionKind(text));
    }
    // A listed bank's own SMS may quote its amount with no currency
    // ("debited by 250.0"); an unlisted sender's never counts that way.
    final bareAmount = channel == Channel.sms && codes.isNotEmpty;
    final normalised = text.replaceAll('\r\n', '\n');
    for (final template in _bundle.templates) {
      if (!template.channels.contains(channel) ||
          !template.senders.any(codes.contains)) {
        continue;
      }
      final match = template.pattern.firstMatch(normalised);
      if (match != null) {
        return _extract(
          channel,
          template,
          match,
          receivedAt,
          normalised,
          bank,
          bareAmount: bareAmount,
        );
      }
    }
    return hasVerb
        ? _readFallback(channel, bank, receivedAt, text, bareAmount: bareAmount)
        : NonFinancial(_nonTransactionKind(text));
  }

  /// Text the generic reader must not read as a payment: a notice, unless a
  /// ledger verb says the account moved money, or an attempt that failed.
  ///
  /// A failure word stops the message unless it is a refund or reversal
  /// credit ("refund for cancelled order"), or a ledger verb reports the
  /// payment and the failure word does not describe it ("debited ... Order
  /// cancelled, refund will be processed"). A failure stated of the payment
  /// itself ("has been returned", "was rejected") always stops it.
  bool _notAPayment(String text, Channel channel) {
    if (_unsure.hasMatch(text)) return true;
    final ledgerVerb = _bundle.completedWords.hasMatch(text);
    if (!ledgerVerb &&
        (_noticeUnlessCompleted.hasMatch(text) ||
            channel == Channel.notification &&
                _notificationNotice.hasMatch(text))) {
      return true;
    }
    if (_rewardPoints.hasMatch(text) &&
        !_spent.hasMatch(text) &&
        !_bundle.completedWords.hasMatch(
          text.replaceAll(_creditedWithPoints, ''),
        )) {
      return true;
    }
    if (!_failedAttempt.hasMatch(text)) return false;
    if (_refundOrReversal.hasMatch(text) &&
        _bundle.creditWords.hasMatch(text)) {
      return false;
    }
    return !ledgerVerb || _failureOfThePayment.hasMatch(text);
  }

  bool _hasMoneyWord(String text) =>
      _bundle.creditWords.hasMatch(text) || _bundle.debitWords.hasMatch(text);

  /// The name payments from [bank] carry on their rows: a template may use a
  /// shorter name than [BankInfo.name] ("Canara" for "Canara Bank").
  String rowNameOf(BankInfo bank) => _bankNameOf(bank.senders.first);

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
  ParseOutcome _readFallback(
    Channel channel,
    String bank,
    DateTime receivedAt,
    String text, {
    required bool bareAmount,
  }) {
    final promo = _promoKind(text);
    if (promo != null) return NonFinancial(promo);
    final facts =
        _matchesAny(_bundle.notCompleted, text) || _notAPayment(text, channel)
        ? null
        : readGeneric(
            text,
            bundle: _bundle,
            bank: bank,
            receivedAt: receivedAt,
            bareAmount: bareAmount,
          );
    if (facts == null) return const Unknown(UnknownReason.noTemplate);
    // A bare "payment successful" text names neither account nor reference:
    // it is kept apart so ingest can join it to the bank's own alert.
    final confirmation =
        facts.accountLast4 == null &&
        facts.reference == null &&
        _confirmation.hasMatch(text);
    final billReceipt =
        facts.direction == Direction.credit && isCardBillReceipt(text);
    return Parsed(
      facts,
      kind: billReceipt ? TemplateKind.cardPayment : TemplateKind.payment,
      ParserStamp(
        _bundle.version,
        billReceipt
            ? genericCardPaymentTemplateId
            : confirmation
            ? genericConfirmationTemplateId
            : namesDebitCard(text)
            ? genericDebitCardTemplateId
            : genericTemplateId,
        1,
      ),
    );
  }

  ParseOutcome _extract(
    Channel channel,
    BankTemplate template,
    RegExpMatch match,
    DateTime receivedAt,
    String text,
    String fallbackBank, {
    required bool bareAmount,
  }) {
    final stamp = ParserStamp(_bundle.version, template.id, template.rev);
    String? group(String name) =>
        template.groups.contains(name) ? match.namedGroup(name) : null;

    final amount = Paise.tryParseRupees(group('amount') ?? '');
    if (amount == null || amount.value <= 0) {
      return Rejected(RejectReason.invalidAmount, stamp);
    }
    if (!passesSafety(template, amount, text, _bundle)) {
      return _readFallback(
        channel,
        fallbackBank,
        receivedAt,
        text,
        bareAmount: bareAmount,
      );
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
        creditHint: creditHintOf(text, template.direction),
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
    if (_matchesAny(_bundle.balanceOnly, text) && !hasTransactionAmount(text)) {
      return NonFinancialKind.balanceOnly;
    }
    return NonFinancialKind.other;
  }
}

/// Future, unsuccessful, held or reversed wording. Templates are unaffected;
/// only the generic fallback refuses text that matches (#85).
final _unsure = RegExp(
  r'\b(?:to|shall|would|will) be (?:auto-?)?(?:debited|credited|deducted'
  r'|charged|paid)\b'
  r'|\bscheduled\b|\bnot successful\b|\bcould not\b|\bunable to\b'
  r'|\binsufficient\b|\bpending\b|\bon hold\b|\bupcoming\b'
  r'|\b(?:is|was|has been|been|are) blocked\b'
  // "if unsuccessful, the amount is refunded" closes a completed payment.
  r'|(?<!\bif (?:the (?:transaction|payment|txn) (?:is|was) )?)\bunsuccessful\b'
  r'|\brevers(?:ed|al)\b(?![^\n]*\bcredited\b)'
  r'|\b(?:withdrawal|purchase|daily|transaction|txn|usage) limit\b'
  r'|\blimit (?:has been |is )?(?:set|changed|increased|enhanced|decreased'
  r'|reduced|enabled|updated|modified)\b|\benabled for\b'
  r'|\b(?:payment|collect|money) request\b'
  r'|\b(?:sent |received |presented )?for clearing\b',
  caseSensitive: false,
);

/// Notices that read as a payment only when a ledger verb says the account
/// moved money ([ParserBundle.completedWords]): a mandate, a statement, a
/// promised refund, a delivery, a processing or presentation date. A promise
/// made only for failure ("if unsuccessful, the amount will be refunded",
/// "refund will be processed if it fails") is not a notice.
/// Reward points are not money in the account: a points-only message is not a
/// payment, but a points footer on a completed payment ("Rs 1,250 spent ...
/// You earned reward points worth Rs 12") does not stop it.
final _rewardPoints = RegExp(
  r'\bpoints worth\b|\b(?:credited|added)\s+with\s+[\d,]*\s*(?:reward\s+)?'
  r'points\b',
  caseSensitive: false,
);

/// "credited with 250 reward points": the verb is about points, not money.
final _creditedWithPoints = RegExp(
  r'\b(?:credited|added)\s+with\s+[\d,]*\s*(?:reward\s+)?points\b',
  caseSensitive: false,
);

/// A completed spend that [ParserBundle.completedWords] does not name.
final _spent = RegExp(r'\bspent\b', caseSensitive: false);

/// Notices only an app notification can be: its wording is the app's own, and
/// "initiated" or "being processed" there means the payment is not done. In a
/// bank SMS the same words describe a payment that was made ("NEFT ... has
/// been initiated"), so SMS and email do not use it.
final _notificationNotice = RegExp(
  r'\binitiated\b|\b(?:is|being) process(?:ed|ing)\b',
  caseSensitive: false,
);

final _noticeUnlessCompleted = RegExp(
  r'\bmandate\b'
  r'|\bstatement (?:is )?(?:generated|due|for)\b'
  r'|(?<!\bif\b[^.\n]*)'
  r'\b(?:to|shall|would|will) be (?:processed|delivered|presented|executed'
  r'|refunded)\b(?![^.\n]*\bif\b)',
  caseSensitive: false,
);

/// An attempt that did not go through. Not a failure: "if the txn is
/// rejected", "will be returned", and a fee for someone else's failure
/// ("returned cheque charges", "for dishonoured cheque", "bounced NACH").
final _failedAttempt = RegExp(
  r'(?<!\bif (?:the )?(?:transaction|payment|txn) (?:is|was) )'
  r'(?<!(?:to|shall|would|will) be )'
  r'\b(?:rejected|cancell?ed|not processed|under process|returned|bounced'
  r'|dishonou?red)\b(?!\s+(?:cheque|chq|ecs|nach)\b)',
  caseSensitive: false,
);

/// A failure stated of the payment itself ("has been returned", "was
/// rejected", "returned unpaid"), not of an order or a cheque it mentions.
final _failureOfThePayment = RegExp(
  r'(?<!\bif (?:the )?(?:transaction|payment|txn) )'
  r'\b(?:is|was|were|has been|have been|got|been)\s+(?:rejected|cancell?ed'
  r'|returned|bounced|dishonou?red|not processed)\b'
  r'|\breturned unpaid\b',
  caseSensitive: false,
);

/// A bank's "payment successful" or thank-you text.
final _confirmation = RegExp(
  r'\bthank you\b|\bis successful\b|\bsuccessfully\b',
  caseSensitive: false,
);

/// A refund or reversal credit may mention the failed payment it undoes; it is
/// real money, so it must not be classed as not completed.
final _refundOrReversal = RegExp(
  r'(?<!(?:will|shall|would|to) be )\b(?:refund(?:ed)?|reversed|reversal|credited back)\b',
  caseSensitive: false,
);

bool _matchesAny(List<RegExp> patterns, String text) =>
    patterns.any((p) => p.hasMatch(text));

/// The sender of a bank email: the bank behind it, or null for a sender the
/// user added without naming a bank.
final class EmailSender {
  const EmailSender(this.bank);

  final BankInfo? bank;
}
