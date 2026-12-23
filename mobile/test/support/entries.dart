import 'package:fincy/app/providers.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

/// A ledger entry built by hand, for screens that need an exact shape (huge
/// amounts, long payees) that no SMS fixture has.
LedgerEntry entry({
  int id = 1,
  int paise = 48600,
  Direction direction = Direction.debit,
  DateTime? at,
  String bank = 'HDFC',
  String? last4 = '4521',
  String? counterparty = 'Swiggy',
  String? upiId,
  String? note,
  PaymentMethod method = PaymentMethod.upi,
  LedgerClass? ledgerClass,
  String category = defaultCategory,
  String? subcategory,
  CategorySource categorySource = CategorySource.none,
  String? merchantName,
  String? merchantId,
  int? merchantColor,
  String? patternId,
  TransferKind? transfer,
  TransferPeer? transferPeer,
  bool unsure = false,
  bool looksRight = false,
  bool excluded = false,
  GroupStatus? groupStatus,
  GroupRole? groupRole,
  int? groupId,
  int? myShare,
  String? splitId,
  int? paidPaise,
  int? settledPaise,
  String? settlementId,
  Set<Channel> channels = const {Channel.sms},
}) => LedgerEntry(
  id: id,
  amount: Paise(paise),
  direction: direction,
  ledgerClass:
      ledgerClass ??
      switch (direction) {
        Direction.debit => LedgerClass.spend,
        Direction.credit => LedgerClass.income,
        Direction.unknown => LedgerClass.needsReview,
      },
  occurredAt: at ?? DateTime.utc(2026, 12, 8, 16, 12),
  bank: bank,
  accountLast4: last4,
  counterparty: counterparty,
  upiId: upiId,
  note: note,
  method: method,
  category: category,
  subcategory: subcategory,
  categorySource: categorySource,
  merchantName: merchantName,
  merchantId: merchantId,
  merchantColor: merchantColor,
  patternId: patternId,
  transfer: transfer,
  transferPeer: transferPeer,
  unsure: unsure,
  looksRightConfirmed: looksRight,
  excluded: excluded,
  groupStatus: groupStatus,
  groupRole: groupRole,
  groupId: groupId,
  myShare: myShare == null ? null : Paise(myShare),
  splitId: splitId,
  paidAmount: paidPaise == null ? null : Paise(paidPaise),
  settledPaise: settledPaise == null ? null : Paise(settledPaise),
  settlementId: settlementId,
  channels: channels,
);

/// Makes the ledger stream emit exactly [entries].
Override ledgerOf(List<LedgerEntry> entries) =>
    ledgerProvider.overrideWith((ref) => Stream.value(entries));
