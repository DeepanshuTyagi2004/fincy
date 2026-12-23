import 'package:fincy_engine/fincy_engine.dart'
    show Direction, LedgerClass, LedgerEntry;

import '../../app/format.dart';

/// How many days back a suggested payment can be.
const suggestedDays = 30;

/// How many suggestions the settle page shows.
const maxSuggestions = 4;

/// How many search results the settle page shows.
const maxSearchResults = 8;

/// Whether [entry] can take part in a split or a settle-up: a payment going
/// the given [direction] that counts (not turned off, not a transfer between
/// the user's own accounts), is not inside a linked group (suggested or
/// clubbed: the group's net is what counts) and is not already split or
/// linked to a settle-up. One rule for the swipe, the Payment step and the
/// settle picker.
bool canSplitOrSettle(LedgerEntry entry, {required Direction direction}) =>
    entry.direction == direction &&
    entry.cashPartOf == null &&
    !entry.excluded &&
    entry.ledgerClass != LedgerClass.transfer &&
    entry.groupStatus == null &&
    entry.splitId == null &&
    entry.settlementId == null;

/// Whether [e] can be picked to settle up: money in when the user is
/// [receiving], money out when paying; see [canSplitOrSettle].
bool canSettleWith(LedgerEntry e, {required bool receiving}) =>
    canSplitOrSettle(
      e,
      direction: receiving ? Direction.credit : Direction.debit,
    );

/// Lower-case words of [name], at least three letters, to match against payee
/// names.
List<String> _nameWords(String name) => [
  for (final w in name.toLowerCase().split(RegExp(r'\s+')))
    if (w.length >= 3) w,
];

/// Whether the payee or UPI ID of [e] holds a word of [name].
bool matchesPerson(LedgerEntry e, String name) {
  final hay = [
    e.counterparty,
    e.upiId,
    e.merchantName,
  ].whereType<String>().map((s) => s.toLowerCase()).toList();
  return _nameWords(name).any((w) => hay.any((h) => h.contains(w)));
}

/// The payments to offer first: [canSettleWith] ones from the last
/// [suggestedDays], those whose payee or UPI ID matches [name] first, then the
/// newest first. At most [maxSuggestions].
List<LedgerEntry> suggestPayments(
  List<LedgerEntry> ledger, {
  required bool receiving,
  required String name,
  required DateTime now,
}) {
  final since = now.subtract(const Duration(days: suggestedDays));
  final pool = [
    for (final e in ledger)
      if (canSettleWith(e, receiving: receiving) &&
          !e.occurredAt.isBefore(since) &&
          !e.occurredAt.isAfter(now))
        e,
  ];
  int byDate(LedgerEntry a, LedgerEntry b) =>
      b.occurredAt.compareTo(a.occurredAt);
  final named = pool.where((e) => matchesPerson(e, name)).toList()
    ..sort(byDate);
  final rest = pool.where((e) => !matchesPerson(e, name)).toList()
    ..sort(byDate);
  return [...named, ...rest].take(maxSuggestions).toList();
}

/// The payments whose payee, UPI ID or amount holds [query], newest first, at
/// most [maxSearchResults]. Any date.
List<LedgerEntry> searchPayments(
  List<LedgerEntry> ledger,
  String query, {
  required bool receiving,
}) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return const [];
  final amount = q.replaceAll(RegExp(r'[₹,\s]'), '');
  bool hit(LedgerEntry e) =>
      [
        e.counterparty,
        e.upiId,
        e.merchantName,
      ].whereType<String>().any((s) => s.toLowerCase().contains(q)) ||
      (amount.isNotEmpty &&
          formatRupees(
            e.paidAmount,
            paise: true,
          ).replaceAll(RegExp(r'[₹,\s]'), '').contains(amount));
  final found = [
    for (final e in ledger)
      if (canSettleWith(e, receiving: receiving) && hit(e)) e,
  ]..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
  return found.take(maxSearchResults).toList();
}
