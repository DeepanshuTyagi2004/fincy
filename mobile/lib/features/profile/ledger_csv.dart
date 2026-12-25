import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/format.dart';
import '../../app/subcategories.dart';
import '../transaction/entry_display.dart';
import 'share_csv.dart';

/// The columns of the export, in order.
const ledgerCsvHeader = [
  'Date (IST)',
  'Time (IST)',
  'Type',
  'Direction',
  'Bank amount (INR)',
  'Counted in spend or income (INR)',
  'Category',
  'Subcategory',
  'Payee',
  'UPI ID',
  'Bank',
  'Account (last 4)',
  'Method',
  'Linked group',
  'Note',
];

/// The ledger as CSV (RFC 4180, CRLF line ends), one row per transaction. It
/// starts with a byte order mark, without which Excel garbles ₹ and names.
///
/// Direction and bank amount are what the bank statement shows, so a row can
/// be matched to it. The counted amount is what the row adds to Fincy's spend
/// or income: the share of a split, the unsettled part of a settled credit,
/// the net on a clubbed group's anchor, and zero for a transfer, a card bill,
/// a row in review or a clubbed member. [own] holds the statement's direction
/// where the ledger shows another (see [ownDirections]). A "Linked group" cell
/// has the group id and status or blank.
///
/// Amounts are rupees with two decimals (from integer paise, never floats),
/// dates and times IST wall clock. A cell that starts with `=`, `+`, `-`, `@`,
/// a tab or a line break is prefixed with an apostrophe, so a payee read from
/// an SMS cannot run as a spreadsheet formula.
///
/// [categoryNames] names the user's own categories by id, so the file has
/// their names; a built-in category or subcategory keeps its key.
String ledgerCsv(
  List<LedgerEntry> entries, {
  Map<int, Direction> own = const {},
  Map<String, String> categoryNames = const {},
}) {
  final rows = <List<String>>[
    ledgerCsvHeader,
    for (final e in entries) _row(e, own[e.id] ?? e.direction, categoryNames),
  ];
  return '\uFEFF${rows.map((r) => r.map(_cell).join(',')).join('\r\n')}\r\n';
}

/// Rupees with two decimals, as a plain number a spreadsheet can add up.
String _rupees(Paise amount) {
  final paise = amount.value.abs();
  return '${paise ~/ 100}.${(paise % 100).toString().padLeft(2, '0')}';
}

List<String> _row(
  LedgerEntry e,
  Direction direction,
  Map<String, String> categoryNames,
) {
  final ist = istNow(e.occurredAt);
  String two(int n) => n.toString().padLeft(2, '0');
  final counted =
      e.ledgerClass == LedgerClass.spend || e.ledgerClass == LedgerClass.income;
  return [
    '${ist.year}-${two(ist.month)}-${two(ist.day)}',
    '${two(ist.hour)}:${two(ist.minute)}',
    // The class decides, so a self-transfer or a guess held in review is not
    // labelled as money spent or received. Every payment in a clubbed group,
    // its anchor too, is "Linked": the anchor's class is the group's net.
    e.excluded
        ? 'Not a payment'
        : e.groupStatus == GroupStatus.clubbed
        ? 'Linked'
        : switch (e.ledgerClass) {
            LedgerClass.spend => 'Spent',
            LedgerClass.income => 'Received',
            LedgerClass.transfer => 'Transfer',
            LedgerClass.needsReview => 'Needs review',
            LedgerClass.grouped => 'Linked',
          },
    switch (direction) {
      Direction.debit => 'Debit',
      Direction.credit => 'Credit',
      Direction.unknown => 'Unknown',
    },
    _rupees(e.paidAmount),
    _rupees(counted ? e.amount : const Paise(0)),
    // A received payment exports its income category, blank when it has none.
    switch (e.ledgerClass) {
      LedgerClass.income => e.incomeCategory ?? '',
      // A held credit guess has no income category yet.
      LedgerClass.needsReview when direction == Direction.credit => '',
      _ => categoryNames[e.category] ?? e.category,
    },
    // Blank where the category is.
    switch (e.shownSubcategory) {
      null => '',
      final sub => CustomSubcategories.of(sub)?.name ?? sub,
    },
    e.counterparty ?? '',
    e.upiId ?? '',
    e.bank,
    e.accountLast4 ?? '',
    e.method.name,
    e.groupId == null ? '' : '${e.groupId} ${e.groupStatus!.name}',
    e.note ?? '',
  ];
}

/// The statement's direction of each payment in a clubbed group, by id: the
/// ledger shows the anchor with the group's net direction. [groupOf] reads one
/// group with its payments.
Future<Map<int, Direction>> ownDirections(
  List<LedgerEntry> entries,
  Future<LinkSuggestion?> Function(int id) groupOf,
) async {
  final own = <int, Direction>{};
  for (final id in {
    for (final e in entries)
      if (e.groupStatus == GroupStatus.clubbed) e.groupId!,
  }) {
    for (final m in (await groupOf(id))?.members ?? const <LedgerEntry>[]) {
      own[m.id] = m.direction;
    }
  }
  return own;
}

String _cell(String v) {
  final safe = v.isNotEmpty && '=+-@\t\r\n'.contains(v[0]) ? "'$v" : v;
  final needsQuotes = safe.contains(RegExp('[",\r\n]'));
  return needsQuotes ? '"${safe.replaceAll('"', '""')}"' : safe;
}

/// Hands the CSV to the system share sheet. The platform boundary: tests
/// override [csvSharerProvider].
typedef CsvSharer = Future<void> Function(String csv);

final csvSharerProvider = Provider<CsvSharer>((ref) => shareCsvExternally);
