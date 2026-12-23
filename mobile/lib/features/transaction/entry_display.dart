import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';

import '../../app/categories.dart';
import '../../app/format.dart';
import '../../l10n/gen/app_localizations.dart';
import 'pattern_label.dart';

/// What a transaction is, as a row shows it (#101).
enum TxnKind { spend, received, selfTransfer, cardBill, check, linked }

/// The words for a [PayeeLabel], from the app's own strings.
String payeeLabelString(PayeeLabel label, AppLocalizations l10n) {
  final name = label.name ?? '';
  return switch (label.kind) {
    PayeeLabelKind.payee => name,
    PayeeLabelKind.transferFrom =>
      label.last4 == null
          ? l10n.payeeFromAccountNoDigits(name)
          : l10n.payeeFromAccount(name, label.last4!),
    PayeeLabelKind.transferTo =>
      label.last4 == null
          ? l10n.payeeToAccountNoDigits(name)
          : l10n.payeeToAccount(name, label.last4!),
    PayeeLabelKind.cardBill => l10n.payeeCardBill(name),
    PayeeLabelKind.manual => l10n.txnSourceManual,
    PayeeLabelKind.cashPart => l10n.txnCashPart,
    PayeeLabelKind.method => switch (label.method) {
      PaymentMethod.upi => l10n.payeeMethodUpi(name),
      PaymentMethod.card => l10n.payeeMethodCard(name),
      _ => l10n.payeeMethodOther(name),
    },
  };
}

/// How a ledger entry reads on screen, shared by the Home list and the
/// transaction detail.
extension EntryDisplay on LedgerEntry {
  /// The payee as the bank wrote it, or null when it named none.
  String? get payee => counterparty ?? upiId;

  /// The top-spends group the entry belongs to: what "same payee" means on
  /// every screen and what a list filter by that group matches.
  String get spendKey => spendGroupKey(
    merchantId: merchantId,
    counterparty: counterparty,
    upiId: upiId,
  );

  /// What the row calls its payee (#102): the payee, the transfer pair, the
  /// card bill, else the method and bank. Never "Unknown payee".
  String payeeLabelText(AppLocalizations l10n) =>
      payeeLabelString(payeeLabel, l10n);

  /// The row's type (#101): decides its colour, tile and amount.
  TxnKind get txnKind {
    // The anchor of a clubbed group carries the net and takes the group's kind
    // whatever its class (#105).
    if (isClubbedAnchor) return TxnKind.linked;
    return switch (ledgerClass) {
      LedgerClass.spend => TxnKind.spend,
      LedgerClass.income => TxnKind.received,
      LedgerClass.needsReview => TxnKind.check,
      LedgerClass.grouped => TxnKind.linked,
      LedgerClass.transfer =>
        transfer == TransferKind.cardBill
            ? TxnKind.cardBill
            : TxnKind.selfTransfer,
    };
  }

  /// The one row that stands for a clubbed group in every list (#105).
  bool get isClubbedAnchor =>
      groupStatus == GroupStatus.clubbed && groupRole == GroupRole.anchor;

  /// A payment folded into a clubbed group: it shows only on the group page.
  bool get isClubbedMember =>
      groupStatus == GroupStatus.clubbed && groupRole == GroupRole.member;

  /// The income category of a received payment, or null when it has none to
  /// show: a credit nobody sorted is `other_income` (or the old `other`) with
  /// source none, and that is "no category", not "Other income".
  String? get incomeCategory =>
      ledgerClass == LedgerClass.income &&
          kIncomeCategories.contains(category) &&
          !(category == 'other_income' && categorySource == CategorySource.none)
      ? category
      : null;

  /// Fincy's guess at the category of a credit nobody sorted: a company-like
  /// payer is salary, a person is from friends and family. Null for any other
  /// payment. Includes a credit held for review; the category sheet marks it.
  String? get creditGuess =>
      direction == Direction.credit && categorySource == CategorySource.none
      ? guessIncomeCategory(counterparty: counterparty, upiId: upiId).category
      : null;

  /// The unconfirmed guess a received payment shows (#173): [creditGuess] on a
  /// received payment that has no income category yet. Null otherwise.
  String? get incomeGuess =>
      txnKind == TxnKind.received && incomeCategory == null
      ? creditGuess
      : null;

  /// The category a payment shows: a spend's pick ("transport/auto"), or a
  /// received payment's income category when it has one.
  String? get shownCategory => switch (ledgerClass) {
    LedgerClass.spend => pick,
    LedgerClass.income => incomeCategory,
    _ => null,
  };

  /// The coloured word on a row: the category for a spend or a sorted credit,
  /// "{category}?" for a credit with a guess, "Other income" for one without,
  /// else the type.
  ///
  /// A linked group says how many payments it holds when [linkedCount] is known.
  String typeLabel(AppLocalizations l10n, {int? linkedCount}) {
    final name = categoryLabel(l10n, pick);
    return switch (txnKind) {
      TxnKind.spend =>
        this.patternId != null
            ? l10n.txnTypeSpendPattern(name)
            : isManual
            ? l10n.txnTypeSpendManual(name)
            : name,
      TxnKind.received =>
        incomeCategory != null
            ? categoryLabel(l10n, incomeCategory!)
            : incomeGuess != null
            ? l10n.txnTypeIncomeGuess(categoryLabel(l10n, incomeGuess!))
            : categoryLabel(l10n, 'other_income'),
      TxnKind.selfTransfer || TxnKind.cardBill => transferLabel(l10n),
      TxnKind.check => excluded ? l10n.txnNotPayment : l10n.txnTypeCheck,
      TxnKind.linked =>
        linkedCount == null
            ? l10n.txnTypeLinkedPlain
            : l10n.txnTypeLinked(linkedCount),
    };
  }

  AmountSign get sign => switch (ledgerClass) {
    LedgerClass.spend => AmountSign.spend,
    LedgerClass.income => AmountSign.income,
    LedgerClass.needsReview ||
    LedgerClass.transfer ||
    LedgerClass.grouped => AmountSign.none,
  };

  bool get isTransfer => ledgerClass == LedgerClass.transfer;

  /// A guess from an unlisted sender, held in review with the direction it
  /// read. It is in no total until the user confirms it.
  bool get isHeldGuess => showsUnsure && ledgerClass == LedgerClass.needsReview;

  /// "Card bill" or "Self-transfer"; only meaningful for a transfer.
  String transferLabel(AppLocalizations l10n) =>
      transfer == TransferKind.cardBill
      ? l10n.txnCardBill
      : l10n.txnSelfTransfer;

  /// Why the row has its category, or null when there is nothing to say.
  /// [pattern] is the candidate behind [patternId], when it is still listed.
  String? whyCategory(AppLocalizations l10n, {PatternCandidate? pattern}) {
    return switch (categorySource) {
      CategorySource.userRule => l10n.txnWhyRule,
      CategorySource.keyword =>
        ledgerClass == LedgerClass.income
            ? l10n.txnWhyIncomeWording
            : l10n.txnWhyName,
      CategorySource.learned =>
        ledgerClass == LedgerClass.income
            ? l10n.txnWhyLearnedIncome(categoryLabel(l10n, category))
            : l10n.txnWhyLearned(categoryLabel(l10n, category)),
      CategorySource.scan => l10n.txnWhyScan(categoryLabel(l10n, category)),
      CategorySource.merchant when merchantName != null => l10n.txnWhyMerchant(
        merchantName!,
        categoryLabel(l10n, pick),
      ),
      CategorySource.pattern when pattern != null => l10n.txnWhyPattern(
        _lowerFirst(patternTitle(l10n, pattern)),
      ),
      _ => null,
    };
  }

  /// What `TxnTile` shows for a name with no letter or digit for initials.
  IconData get icon => switch (ledgerClass) {
    _ when isManual => Icons.edit_note_rounded,
    LedgerClass.income => Icons.account_balance_wallet_outlined,
    _ => switch (method) {
      PaymentMethod.upi => Icons.north_east_rounded,
      PaymentMethod.card => Icons.credit_card_outlined,
      PaymentMethod.other => Icons.receipt_long_outlined,
    },
  };

  /// How it was paid; a manual entry says it was added by the user.
  String methodLabel(AppLocalizations l10n) => switch (method) {
    _ when cashPartOf != null => l10n.txnCashPart,
    _ when isManual => l10n.txnSourceManual,
    PaymentMethod.upi => l10n.methodUpi,
    PaymentMethod.card => l10n.methodCard,
    PaymentMethod.other => l10n.methodOther,
  };

  /// Where the data came from, by the channels that saw it (#128): sms, email,
  /// notification, in that order.
  String sourceLabel(AppLocalizations l10n) {
    if (cashPartOf != null) return l10n.txnCashPart;
    if (isManual) return l10n.txnSourceManual;
    if (channels.length == 1 && channels.contains(Channel.statement)) {
      return l10n.sourceStatement;
    }
    final sms = channels.contains(Channel.sms);
    final email = channels.contains(Channel.email);
    final note = channels.contains(Channel.notification);
    return switch ((sms, email, note)) {
      (true, true, true) => l10n.txnSourceAll,
      (true, true, false) => l10n.txnSourceSmsEmail,
      (true, false, true) => l10n.txnSourceSmsNotification,
      (false, true, true) => l10n.txnSourceEmailNotification,
      (false, true, false) => l10n.txnSourceEmail,
      (false, false, true) => l10n.txnSourceNotification,
      _ => l10n.txnSourceValue,
    };
  }

  /// [sourceLabel] for a tight row: a plain bank SMS drops "read on this
  /// phone".
  String shortSourceLabel(AppLocalizations l10n) {
    final label = sourceLabel(l10n);
    return label == l10n.txnSourceValue ? l10n.txnSourceShort : label;
  }
}

/// Lower-cases the first letter only, so a payee's name keeps its capitals.
String _lowerFirst(String text) =>
    text.isEmpty ? text : text[0].toLowerCase() + text.substring(1);
