import 'dart:math' as math;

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
import 'strict.dart';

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

  /// Every code of the banks each template names, so a new sender code is
  /// added to the bank alone.
  late final Map<BankTemplate, Set<String>> _bankCodes = {
    for (final t in _bundle.templates)
      t: {for (final s in t.senders) ...?_bySender[s]?.senders},
  };

  /// The templates for a message from [codes]: those naming one of them, then
  /// the other templates of their banks.
  Iterable<BankTemplate> _templatesFor(Set<String> codes) => _bundle.templates
      .where((t) => t.senders.any(codes.contains))
      .followedBy(
        _bundle.templates.where(
          (t) =>
              !t.senders.any(codes.contains) &&
              _bankCodes[t]!.any(codes.contains),
        ),
      );

  /// The words the banks of each sender code call themselves by.
  late final Map<String, Set<String>> _wordsOfCode = {
    for (final b in _bundle.banks)
      for (final s in b.senders) s: b.words,
  };
  late final Set<String> _companionIds = {
    for (final t in _bundle.templates)
      if (t.companion) t.id,
  };

  /// The upper-case bank code of [sender] (`HDFCBK` for `AD-HDFCBK` or
  /// `ADHDFCBKS`), or null if [sender] is not a bank sender or its code is not
  /// in the bank list. A `bankSender` pattern with no capture group never
  /// matches a bank.
  String? senderCode(String sender) {
    final raw = rawSenderCode(sender);
    return raw == null ? null : resolveBankCode(raw, _bySender);
  }

  /// The code an event is filed under: [senderCode], or the raw code of an
  /// unlisted sender read by the generic fallback (#85).
  @internal
  String? eventSenderCode(String sender) =>
      senderCode(sender) ?? rawSenderCode(sender);

  /// The upper-case code the `bankSender` pattern captures, listed or not: an
  /// event stored before the sender's bank was listed is keyed on it.
  @internal
  String? rawSenderCode(String sender) {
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
    final unlisted = code == null ? rawSenderCode(sms.sender) : null;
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
    if (!_address.hasMatch(address)) return null;
    // A sender the user added is trusted: the user chose it.
    final added = userSenders.containsKey(address);
    for (final b in _bundle.banks) {
      for (final s in b.emailSenders) {
        if (_sentBy(address, s)) {
          return EmailSender(b, strict: b.strict && !added);
        }
      }
    }
    return added ? EmailSender(_byId[userSenders[address]]) : null;
  }

  /// One `@`, and a host with no empty label.
  static final _address = RegExp(r'^[^@]+@[^@.]+(?:\.[^@.]+)*$');

  /// Whether [address] is [entry], or is at the domain an `@domain` entry
  /// names. A `.bank.in` entry also covers its subdomains: only a licensed
  /// bank can hold such a domain, and alerts often come from one of its own
  /// subdomains (`alerts.sbi.bank.in`). Any other domain is matched exactly.
  static bool _sentBy(String address, String entry) =>
      address == entry ||
      entry.startsWith('@') &&
          (address.endsWith(entry) ||
              entry.endsWith('.bank.in') &&
                  address.endsWith('.${entry.substring(1)}'));

  /// Parses an email already matched to [sender] by [emailSender].
  ParseOutcome parseEmail(IncomingEmail email, EmailSender sender) {
    final bank = sender.bank;
    final text = '${email.subject.reveal()}\n${email.body.reveal()}';
    final outcome = _read(
      Channel.email,
      text,
      email.receivedAt,
      codes: bank == null ? const {} : bank.senders.toSet(),
      bank: bank == null ? unknownEmailBank : _bankNameOf(bank.senders.first),
    );
    return sender.strict
        ? _heldUnless(
            outcome,
            (facts) => isPlainEmail(
              email.subject.reveal(),
              email.body.reveal(),
              facts,
            ),
          )
        : outcome;
  }

  /// [outcome], held for the user when it is a generic reading that [plain]
  /// does not trust. A template reading is as sure as before.
  ParseOutcome _heldUnless(
    ParseOutcome outcome,
    bool Function(TransactionFacts) plain,
  ) =>
      outcome is Parsed &&
          isGenericTemplateId(outcome.stamp.templateId) &&
          !plain(outcome.facts)
      ? Parsed(
          outcome.facts,
          outcome.stamp,
          kind: outcome.kind,
          companion: outcome.companion,
          doubted: outcome.doubted,
          unclear: true,
        )
      : outcome;

  /// The app a notification from [package] comes from, or null when Fincy
  /// does not read that package.
  @internal
  NotificationApp? notificationApp(String package) => _byPackage[package];

  /// Parses a notification already matched to [app].
  ParseOutcome parseNotification(IncomingNotification n, NotificationApp app) {
    final bank = app.bank == null ? null : _byId[app.bank];
    final outcome = _read(
      Channel.notification,
      '${n.title.reveal()}\n${n.text.reveal()}',
      n.postedAt,
      codes: {app.app.toUpperCase(), if (bank != null) ...bank.senders},
      bank: bank == null ? app.name : _bankNameOf(bank.senders.first),
    );
    if (!app.strict) return outcome;
    return _heldUnless(
      outcome,
      (facts) => isPlainNotification(n.title.reveal(), n.text.reveal(), facts, [
        app.name,
        if (bank != null) ...[bank.name, rowNameOf(bank)],
      ]),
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

  /// Whether [bank] is a name a listed bank's rows carry, not the code of a
  /// sender the bank list does not know.
  @internal
  bool isListedBank(String bank) => _bankIdByName.containsKey(bank);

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
      doubted: outcome.doubted,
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
    final footer = _footer.firstMatch(text);
    if (footer != null &&
        _onOwnAccount(text.substring(0, footer.start), _moved)) {
      text = text.substring(0, footer.start);
      // "Rs.12,000 spent in Nov. Spend Rs.8,000 more and [get ...]": a sum of
      // past spending, not a payment with an offer under it.
      if (_spendMore.hasMatch(text)) {
        return const NonFinancial(NonFinancialKind.promo);
      }
    }
    if (_isNoPayment(text)) {
      return const NonFinancial(NonFinancialKind.other);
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
      return NonFinancial(_nonTransactionKind(text, receivedAt));
    }
    // A listed bank's own SMS may quote its amount with no currency
    // ("debited by 250.0"); an unlisted sender's never counts that way.
    final bareAmount = channel == Channel.sms && codes.isNotEmpty;
    final bankWords = {for (final c in codes) ...?_wordsOfCode[c]};
    final normalised = text.replaceAll('\r\n', '\n');
    for (final template in _templatesFor(codes)) {
      if (!template.channels.contains(channel)) continue;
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
          bankWords: bankWords,
        );
      }
    }
    return hasVerb
        ? _readFallback(
            channel,
            bank,
            receivedAt,
            text,
            bareAmount: bareAmount,
            bankWords: bankWords,
          )
        : NonFinancial(_nonTransactionKind(text, receivedAt));
  }

  /// Text that quotes an amount and a money word but moved none of the user's
  /// money: no template and no generic reading may make a payment of it.
  bool _isNoPayment(String text) {
    if (_staffNotice.hasMatch(text)) return true;
    if (_beneficiaryConfirm.hasMatch(text) &&
        !_onOwnAccount(text, _debitMoved)) {
      return true;
    }
    final entries = _drEntry.allMatches(text).take(2).toList();
    return [
          for (final rule in _noMovement) rule.firstMatch(text),
          if (entries.length == 2) entries.first,
        ].nonNulls.any(
          (m) => !_onOwnAccount(text.substring(0, m.start), _moved),
        ) ||
        _voucherReceived.hasMatch(text) &&
            !_bundle.debitWords.hasMatch(text) &&
            accountLast4In(text) == null;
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
            _autoPayNotice.hasMatch(text) ||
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
  String _bankNameOf(String code) =>
      _templatesFor({code}).firstOrNull?.bank ?? _bySender[code]!.name;

  /// The generic reading (#85), for text no template read safely. Promotional,
  /// reminder and not-completed text is never read as a payment.
  ParseOutcome _readFallback(
    Channel channel,
    String bank,
    DateTime receivedAt,
    String text, {
    required bool bareAmount,
    required Set<String> bankWords,
  }) {
    final promo = _promoKind(text, receivedAt);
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
            bankWords: bankWords,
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
    final ending = facts.accountLast4;
    final cash =
        facts.direction == Direction.debit &&
        ending != null &&
        isCashWithdrawal(text);
    return Parsed(
      facts,
      kind: billReceipt ? TemplateKind.cardPayment : TemplateKind.payment,
      ParserStamp(
        _bundle.version,
        billReceipt
            ? genericCardPaymentTemplateId
            : confirmation
            ? genericConfirmationTemplateId
            : cash
            ? isBankCardEnding(text, ending)
                  ? genericCashDebitCardTemplateId
                  : genericCashTemplateId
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
    required Set<String> bankWords,
  }) {
    final stamp = ParserStamp(_bundle.version, template.id, template.rev);
    String? group(String name) =>
        template.groups.contains(name) ? match.namedGroup(name) : null;

    final amount = Paise.tryParseRupees(group('amount') ?? '');
    if (amount == null || amount.value <= 0) {
      return Rejected(RejectReason.invalidAmount, stamp);
    }
    if (!passesSafety(template, amount, text, _bundle, bankWords)) {
      return _readFallback(
        channel,
        fallbackBank,
        receivedAt,
        text,
        bareAmount: bareAmount,
        bankWords: bankWords,
      );
    }
    var counterparty = group('counterparty');
    final account = group('account');
    final upi = group('upi');
    if (template.guarded) {
      // A shop may be called "Returned Goods": failure words count outside
      // the payee. A clear failure counts anywhere.
      final outside = counterparty == null
          ? text
          : text.replaceFirst(counterparty, ' ');
      if (_undone.hasMatch(text) ||
          template.direction == Direction.debit && _refunded.hasMatch(text) ||
          _notAPayment(outside, channel)) {
        return const Unknown(UnknownReason.noTemplate);
      }
      // A weak word about this payment leaves it to the generic reading. One
      // further on closes a completed payment.
      final amountAt = text.indexOf(group('amount')!, match.start);
      // "Cr. to kirana@ybl. Ref:6338 timed out" is one sentence.
      final end = sentenceEnd
          .allMatches(text, amountAt)
          .where((m) => !text.startsWith(_goesOn, m.end));
      final about = text.substring(0, end.firstOrNull?.end ?? text.length);
      if (_doubt.hasMatch(about) || _mandateNotice.hasMatch(text)) {
        // Only the template knows this opening: without it no money moved.
        if (!_hasMoneyWord(text.replaceFirst(_transferOpening, ''))) {
          return const Unknown(UnknownReason.noTemplate);
        }
        final read = _readFallback(
          channel,
          fallbackBank,
          receivedAt,
          text,
          bareAmount: bareAmount,
          bankWords: bankWords,
        );
        return read is Parsed && _unpaid.hasMatch(about)
            ? Parsed(read.facts, read.stamp, kind: read.kind, doubted: true)
            : read;
      }
      // Cash is a mark only the generic reading carries.
      if (template.direction == Direction.debit && isCashWithdrawal(text)) {
        final generic = _readFallback(
          channel,
          fallbackBank,
          receivedAt,
          text,
          bareAmount: bareAmount,
          bankWords: bankWords,
        );
        final last4 = account?.substring(math.max(0, account.length - 4));
        if (generic is Parsed &&
            generic.facts.amount == amount &&
            generic.facts.accountLast4 == last4) {
          return generic;
        }
      }
    }
    final occurredAt = template.hasDate ? _istInstant(group) : receivedAt;
    if (occurredAt == null) return Rejected(RejectReason.invalidDate, stamp);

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
        counterparty: switch (counterparty) {
          final raw? when template.guarded => payeeNameFrom(raw),
          final raw? => CounterpartyName.tryFrom(raw),
          null => template.guarded ? payeeIn(text) : null,
        },
        upiId: upi != null
            ? UpiId.tryParse(upi)
            : (template.guarded ? upiIdIn(text) : null),
        reference:
            group('ref') ?? (template.guarded ? referenceIn(text) : null),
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

  NonFinancialKind? _promoKind(String text, DateTime receivedAt) {
    if (_matchesAny(_bundle.loanAd, text)) return NonFinancialKind.loanAd;
    // An offer line under a finished debit is a footer.
    if (_bundle.promo.any((r) {
          final m = r.firstMatch(text);
          return m != null && !_debitDone(text.substring(0, m.start));
        }) &&
        !_cashbackPaid(text, receivedAt)) {
      return NonFinancialKind.promo;
    }
    // "debited from a/c X for EMI due on 05-12": paid, so the due date after
    // it is no reminder.
    if (!_onOwnAccount(text, _hasBeenDebited) &&
        _bundle.reminder.any((r) {
          final m = r.firstMatch(text);
          return m != null &&
              !_onOwnAccount(text.substring(0, m.start), _moved);
        })) {
      return NonFinancialKind.reminder;
    }
    return null;
  }

  /// Whether [text] says money left the user's own account, not that it may
  /// ("when Rs 500 is debited") or that a past spend can become an EMI. It
  /// must be about one payment: a sum of past spending ("Rs.12,000 spent in
  /// Nov, spend Rs.8,000 more") names no day, reference or balance.
  static bool _debitDone(String text) =>
      _onOwnAccount(text, _debitMoved) &&
      !_aboutADebit.hasMatch(text) &&
      (_paymentDay.hasMatch(text) ||
          _balanceLeft.hasMatch(text) ||
          referenceIn(text) != null);

  /// A cashback the message says has reached the account or card by now.
  /// Offers name a condition, a promise or a date to come instead.
  bool _cashbackPaid(String text, DateTime receivedAt) {
    final m = _cashbackCredit.firstMatch(text);
    return m != null &&
        _cashback.hasMatch(text) &&
        _cashbackArrived.hasMatch(text) &&
        !_offerWords.hasMatch(text) &&
        _datePassed(m, receivedAt);
  }

  NonFinancialKind _nonTransactionKind(String text, DateTime receivedAt) {
    final promo = _promoKind(text, receivedAt);
    if (promo != null) return promo;
    if (_matchesAny(_bundle.balanceOnly, text) && !hasTransactionAmount(text)) {
      return NonFinancialKind.balanceOnly;
    }
    return NonFinancialKind.other;
  }
}

/// A notice to bank staff about a customer's account.
final _staffNotice = RegExp(
  r'\bcontact\s+(?:the\s+)?customer\s+to\s+explore\b',
  caseSensitive: false,
);

/// The bank confirming that money already sent has arrived: not income.
final _beneficiaryConfirm = RegExp(
  r'\byour\s+(?:neft|imps|rtgs)\b[^\n]{0,120}?\bcredited\s+to\s+(?:the\s+)?'
  r'(?:beneficiary\b|(?!your\b)[a-z]*\s*a/c\b[^\n]{0,40}?\bof\b(?!\s+yours))'
  r'|\b(?:neft|imps|rtgs)\b[^\n]{0,100}?\bcredited\s+to\s+(?:the\s+)?'
  r'beneficiary\b',
  caseSensitive: false,
);

/// A footer about what may yet happen, or an offer. Under a finished movement
/// it says nothing of that movement, so it is not read.
final _footer = RegExp(
  r'\bif\s+(?:the\s+)?(?:(?:txn|transaction|payment)\s+)?(?:is\s+)?'
  r'(?:failed|fails)\b[^\n]{0,80}?\brevers'
  r'|\boffer\s*:'
  r'|\bto\s+convert\b'
  r'|\b(?:atm|daily)\s+(?:cash\s+)?withdrawal limit\b'
  r'|\bfor\s+(?:purchase\s+)?limit change\b'
  r'|\bget\s+(?:\d{1,2}%|rs\.?\s*\d[\d,]*)\s+(?:cashback|off)\b',
  caseSensitive: false,
);

/// "EMI due on 05-12 has been debited": paid, whatever the due date says.
final _hasBeenDebited = RegExp(
  r'\bhas been (?:debited|deducted)\b',
  caseSensitive: false,
);

/// Wording that says no money of the user's moved. A completed movement of
/// their own account that stands before it is still a payment: these are
/// often footers.
final _noMovement = [
  RegExp(
    r'\b(?:a/c|acct|account)(?:\s*(?:no\.?\s*)?[x*.\d]+)?\s+(?:is|has|was)\s+'
    r'not\s+(?:been\s+)?debited\b',
    caseSensitive: false,
  ),
  // A warning that quotes the alert a fraudster would send.
  RegExp(
    r'\b(?:fake|fraud(?:ulent)?|beware|do not trust)\b[^\n]{0,60}?'
    r'\b(?:alerts?|sms(?:es)?|messages?)\s+(?:such as|like|stating|saying)\s*'
    r'''[:\-"']*\s*(?:your\b|rs|inr|dear)''',
    caseSensitive: false,
  ),
  RegExp(
    r'\bfraudsters?\s+sends?\s+(?:sms(?:es)?|messages?)\b',
    caseSensitive: false,
  ),
  // "You can convert your outstanding into SmartEMI".
  RegExp(
    r'\bconvert\s+your\b[^\n]{0,80}?\boutstanding\b[^\n]{0,80}?emi',
    caseSensitive: false,
  ),
  // "If txn fails, Rs 500 gets reversed to your A/c".
  RegExp(
    r'\bif\b[^.\n]{0,40}?\bfail(?:s|ed)?\b[^\n]{0,60}?\brevers',
    caseSensitive: false,
  ),
];

/// A finished movement. "will be debited", "gets debited" and "not yet
/// debited" are not one.
const _notYet =
    r'(?<!\b(?:not|be|never|get|gets|yet) )(?<!\bnot been )'
    r'(?<!\b(?:be|get|gets) auto[ -])(?<![a-z])';
final _debitMoved = RegExp(
  '$_notYet(?:debited|deducted|spent|withdrawn|transferred|sent|paid)\\b'
  r'|\bdr\s+(?:rs\.?\s*)?\d',
  caseSensitive: false,
);
final _spendMore = RegExp(
  r'\bspend\s+(?:rs\.?|inr|₹)\s*[\d,.]+\s+more\b',
  caseSensitive: false,
);
final _aboutADebit = RegExp(
  r'\b(?:when|whenever|if|once|every time)\b[^\n]{0,80}?\b(?:debited|deducted'
  r'|spent|withdrawn|transferred|sent|paid)\b'
  r'|\b(?:debited|spent|sent|paid)\b[^\n.]{0,80}?\b(?:can|may|eligible)\b',
  caseSensitive: false,
);

/// The day of one payment, not an end of a period ("since 01-11-26").
final _paymentDay = RegExp(
  r'(?<!\b(?:since|from|to|till|until|by|before|between|and|upto|up to)\s+)'
  r'\b\d{1,2}(?:[-/.]\d{1,2}[-/.]|[-/ ]?(?:jan|feb|mar|apr|may|jun|jul|aug'
  r'|sep|oct|nov|dec)[a-z]*[-/ ,]{0,2})(?:20)?\d{2}\b'
  r'|\b20\d{2}-\d{2}-\d{2}\b',
  caseSensitive: false,
);
final _balanceLeft = RegExp(
  r'\b(?:avl|avail(?:able)?)\b\.?\s*(?:bal|lmt|limit)',
  caseSensitive: false,
);
final _moved = RegExp(
  '$_notYet(?:debited|deducted|spent|withdrawn|transferred|sent|paid|credited'
  r'|deposited|received)\b|\bdr\s+(?:rs\.?\s*)?\d',
  caseSensitive: false,
);

/// Whether [text] says [verb] happened to an account or card it names.
bool _onOwnAccount(String text, RegExp verb) =>
    verb.hasMatch(text) && accountLast4In(text) != null;

final _voucherReceived = RegExp(
  r'\breceived\b[^\n]{0,60}?\b(?:e-?)?(?:gift\s?)?voucher\b',
  caseSensitive: false,
);

/// A dated line of a mini statement ("02/12/26: 100.00 DR"), or "DR 100.00".
final _drEntry = RegExp(
  r'\b\d{2}[-/](?:\d{2}|[a-z]{3})(?:[-/]\d{2,4})?:?\s*(?:[a-z]+\s+)?'
  r'(?:dr\s+[\d,]+\.\d{2}|[\d,]+\.\d{2}\s*dr)\b',
  caseSensitive: false,
);

final _cashback = RegExp(r'\bcash\s?back\b', caseSensitive: false);

/// The cashback is said to have arrived, or names the user's account or card.
final _cashbackArrived = RegExp(
  r'\b(?:has been|is|was) credited\b'
  r'|\b(?:your|credited (?:to|in))\b[^\n]{0,40}?\b(?:a/c|acct|account|card)\b',
  caseSensitive: false,
);

/// "credited to your Card on 02-Dec-26": day, month and any year.
final _cashbackCredit = RegExp(
  r'\bcredited\b[^\n]{0,80}?\bon\s+(\d{1,2})[-/ ]?'
  r'(?:(\d{1,2})(?!\d)|(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*)'
  r"(?:[-/ ,']*(\d{4}|\d{2})(?![\d:]))?",
  caseSensitive: false,
);
const _months = [
  'jan', 'feb', 'mar', 'apr', 'may', 'jun', //
  'jul', 'aug', 'sep', 'oct', 'nov', 'dec',
];
final _offerWords = RegExp(
  r'\b(?:will|shall|can|may|get|earn|win|up ?to|offer|apply|avail|use|shop|'
  r'spend)\b|t&c',
  caseSensitive: false,
);

/// Whether the date [m] names has come by the day of [receivedAt] in India.
/// With no year it must be within the 45 days before.
bool _datePassed(RegExpMatch m, DateTime receivedAt) {
  final day = int.parse(m[1]!);
  final month = m[2] != null
      ? int.parse(m[2]!)
      : _months.indexOf(m[3]!.toLowerCase()) + 1;
  final year = int.tryParse(m[4] ?? '');
  final ist = receivedAt.toUtc().add(const Duration(hours: 5, minutes: 30));
  final today = DateTime.utc(ist.year, ist.month, ist.day);
  if (year != null) {
    final full = year < 100 ? 2000 + year : year;
    return !DateTime.utc(full, month, day).isAfter(today);
  }
  var date = DateTime.utc(today.year, month, day);
  if (date.isAfter(today)) {
    date = DateTime.utc(today.year - 1, month, day);
  }
  return today.difference(date) <= const Duration(days: 45);
}

/// Future, unsuccessful, held or reversed wording. Templates are unaffected;
/// only the generic fallback refuses text that matches (#85).
final _unsure = RegExp(
  r'\b(?:to|shall|would|will) be (?:auto-?)?(?:debited|credited|deducted'
  r'|charged|paid)\b(?! to (?:the )?beneficiary\b)'
  r'|\bscheduled\b|\bnot successful\b|\bcould not\b|\bunable to\b'
  r'|\binsufficient\b|\bpending\b|\bon hold\b|\bupcoming\b'
  r'|\b(?:is|was|has been|been|are) blocked\b'
  // "if unsuccessful, the amount is refunded" closes a completed payment.
  r'|(?<!\bif (?:the (?:transaction|payment|txn) (?:is|was) )?)\bunsuccessful\b'
  // A reversal already made says where the money went, or "credited".
  r'|(?<!\bcredited\b[^\n]{0,120})(?<!(?:will|shall|would|to) be )'
  r'\brevers(?:ed|al)\b(?![^\n]*\bcredited\b)'
  r'(?!\s+(?:back\s+)?(?:to|into|in)\s+(?:your\s+)?(?:a/c|acct|account|x{2}))'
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

/// An AutoPay set up, changed or stopped: "UPI AutoPay successfully created
/// towards X ... for Rs. 2,250", "AutoPay for X ... for Rs. 700 is paused".
/// The gap stops at the next "autopay", so a long text is scanned once.
final _autoPayNotice = RegExp(
  r'\bset ?up (?:an? |your )?(?:upi )?auto-?pay\b'
  r'|\bauto-?pay\b(?:(?!\bauto-?pay\b)[^\n]){0,160}?'
  r'(?:\b(?:is|was|has been)\s+(?:successfully\s+)?'
  r'|(?<=\bauto-?pay\s+(?:(?:mandate|request)\s+)?(?:successfully\s+)?))'
  r'(?:created|registered|set ?up|activated|enabled|modified|updated|paused'
  r'|resumed|revoked|cancelled|stopped|expired)\b',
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

/// A clear failure: asked of a guarded template's whole text, payee
/// included.
final _undone = RegExp(
  r'\bcould not\b|\bnot (?:be )?completed\b|\bdid not go through\b'
  r'|\bdishonou?red\b|\bdebit hold\b|\b(?:is|was|been) blocked\b'
  r'|\bon approval\b|\bhas requested\b',
  caseSensitive: false,
);

/// Words that also close completed payments ("Next EMI is due"): they count
/// only up to the sentence with the amount, and not after "if".
final _doubt = RegExp(
  r'(?<!\bif\b[^.\n]{0,80})(?:\bis due\b|\bdue\. |\bcancel (?:before|in)\b'
  r'|\bdo not click\b|\bare fraud\b|\bsubject to\b|\bon hold\b|\bin error\b'
  r'|\btimed out\b|\bunder process\b|\bonly after\b'
  r'|\bstanding instruction\b)',
  caseSensitive: false,
);

final _goesOn = RegExp(r'\s*(?:to|(?:upi\s*)?ref|rrn)\b', caseSensitive: false);

/// Doubt that not even the generic reading may count.
final _unpaid = RegExp(
  r'(?<!\bif\b[^.\n]{0,80})(?:\bis due\b|\btimed out\b)',
  caseSensitive: false,
);

/// A mandate that can still be cancelled has not been paid.
final _mandateNotice = RegExp(
  r'\bmandate\b(?=[\s\S]*\bcancel (?:before|in)\b)',
  caseSensitive: false,
);

/// The opening only the HDFC template reads as money moved.
final _transferOpening = RegExp(
  r'^\s*money transfer\s*:',
  caseSensitive: false,
);

/// Money already given back: the debit did not happen. Not "if it fails, it
/// is refunded", which closes a completed payment.
final _refunded = RegExp(
  r'(?<!\bif\b[^.\n]{0,80})(?<!\b(?:will|shall|would|to) be )'
  r'\b(?:refunded|reversed|reversal)\b',
  caseSensitive: false,
);

bool _matchesAny(List<RegExp> patterns, String text) =>
    patterns.any((p) => p.hasMatch(text));

/// The sender of a bank email: the bank behind it, or null for a sender the
/// user added without naming a bank.
final class EmailSender {
  const EmailSender(this.bank, {this.strict = false});

  final BankInfo? bank;

  /// Its mail counts by itself only when plain (see `strict.dart`).
  final bool strict;
}
