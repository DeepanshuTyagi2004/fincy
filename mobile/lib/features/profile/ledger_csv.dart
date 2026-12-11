import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/format.dart';
import '../transaction/entry_display.dart';
import 'share_csv.dart';

/// The columns of the export, in order.
const ledgerCsvHeader = [
  'Date (IST)',
  'Time (IST)',
  'Type',
  'Direction',
  'Amount (INR)',
  'Category',
  'Payee',
  'UPI ID',
  'Bank',
  'Account (last 4)',
  'Method',
  'Linked group',
];

/// The ledger as CSV (RFC 4180, CRLF line ends): one row per transaction,
/// each with its own amount and direction as on the bank statement (see
/// [withOwnAmounts]; a clubbed group's net is not exported), and a "Linked
/// group" cell with the group id and status or blank. Amounts in rupees with two decimals (from integer paise, never floats),
/// dates and times as IST wall clock. A cell that starts with `=`, `+`, `-`,
/// `@`, a tab or a return is prefixed with an apostrophe, so a payee read
/// from an SMS cannot run as a spreadsheet formula.
String ledgerCsv(List<LedgerEntry> entries) {
  final rows = <List<String>>[
    ledgerCsvHeader,
    for (final e in entries) _row(e),
  ];
  return '${rows.map((r) => r.map(_cell).join(',')).join('\r\n')}\r\n';
}

List<String> _row(LedgerEntry e) {
  final ist = istNow(e.occurredAt);
  String two(int n) => n.toString().padLeft(2, '0');
  final paise = e.amount.value.abs();
  return [
    '${ist.year}-${two(ist.month)}-${two(ist.day)}',
    '${two(ist.hour)}:${two(ist.minute)}',
    // The class decides, so a self-transfer or a guess held in review is not
    // labelled as money spent or received. Every payment in a clubbed group,
    // its anchor too, is "Linked": the anchor's class is the group's net.
    e.groupStatus == GroupStatus.clubbed
        ? 'Linked'
        : switch (e.ledgerClass) {
            LedgerClass.spend => 'Spent',
            LedgerClass.income => 'Received',
            LedgerClass.transfer => 'Transfer',
            LedgerClass.needsReview => 'Needs review',
            LedgerClass.grouped => 'Linked',
          },
    switch (e.direction) {
      Direction.debit => 'Debit',
      Direction.credit => 'Credit',
      Direction.unknown => 'Unknown',
    },
    '${paise ~/ 100}.${two(paise % 100)}',
    // A received payment exports its income category, blank when it has none.
    switch (e.ledgerClass) {
      LedgerClass.income => e.incomeCategory ?? '',
      // A held credit guess has no income category yet.
      LedgerClass.needsReview when e.direction == Direction.credit => '',
      _ => e.category,
    },
    e.counterparty ?? '',
    e.upiId ?? '',
    e.bank,
    e.accountLast4 ?? '',
    e.method.name,
    e.groupId == null ? '' : '${e.groupId} ${e.groupStatus!.name}',
  ];
}

/// [entries] with each clubbed group's anchor swapped for its own amount and
/// direction: the ledger shows the anchor as the group's net, a bank
/// statement does not. [groupOf] reads one group with its payments.
Future<List<LedgerEntry>> withOwnAmounts(
  List<LedgerEntry> entries,
  Future<LinkSuggestion?> Function(int id) groupOf,
) async {
  final own = <int, LedgerEntry>{};
  for (final id in {
    for (final e in entries)
      if (e.groupStatus == GroupStatus.clubbed) e.groupId!,
  }) {
    for (final m in (await groupOf(id))?.members ?? const <LedgerEntry>[]) {
      own[m.id] = m;
    }
  }
  return [for (final e in entries) own[e.id] ?? e];
}

String _cell(String v) {
  final safe = v.isNotEmpty && '=+-@\t\r'.contains(v[0]) ? "'$v" : v;
  final needsQuotes = safe.contains(RegExp('[",\r\n]'));
  return needsQuotes ? '"${safe.replaceAll('"', '""')}"' : safe;
}

/// Hands the CSV to the system share sheet. The platform boundary: tests
/// override [csvSharerProvider].
typedef CsvSharer = Future<void> Function(String csv);

final csvSharerProvider = Provider<CsvSharer>((ref) => shareCsvExternally);
