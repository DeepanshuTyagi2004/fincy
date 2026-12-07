import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';

import '../../app/format.dart';
import '../../l10n/gen/app_localizations.dart';

/// How a ledger entry reads on screen, shared by the Home list and the
/// transaction detail.
extension EntryDisplay on LedgerEntry {
  /// The payee as the bank wrote it, or null when it named none.
  String? get payee => counterparty ?? upiId;

  /// The payee, or the placeholder.
  String payeeName(AppLocalizations l10n) => payee ?? l10n.unknownPayee;

  AmountSign get sign => switch (ledgerClass) {
    LedgerClass.spend => AmountSign.spend,
    LedgerClass.income => AmountSign.income,
    LedgerClass.needsReview || LedgerClass.transfer => AmountSign.none,
  };

  /// Typed in by the user rather than read from a message.
  bool get isManual => bank == manualBank;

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
    _ when isManual => l10n.txnSourceManual,
    PaymentMethod.upi => l10n.methodUpi,
    PaymentMethod.card => l10n.methodCard,
    PaymentMethod.other => l10n.methodOther,
  };
}
