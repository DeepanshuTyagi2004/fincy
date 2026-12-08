import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/format.dart';
import 'share_csv.dart';

/// The columns of the export, in order.
const ledgerCsvHeader = [
  'Date (IST)',
  'Time (IST)',
  'Type',
  'Amount (INR)',
  'Category',
  'Payee',
  'UPI ID',
  'Bank',
  'Account (last 4)',
  'Method',
];

/// The ledger as CSV (RFC 4180, CRLF line ends): one row per transaction,
/// amounts in rupees with two decimals (from integer paise, never floats),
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
    // labelled as money spent or received.
    switch (e.ledgerClass) {
      LedgerClass.spend => 'Spent',
      LedgerClass.income => 'Received',
      LedgerClass.transfer => 'Transfer',
      LedgerClass.needsReview => 'Needs review',
      LedgerClass.grouped => 'Linked',
    },
    '${paise ~/ 100}.${two(paise % 100)}',
    e.category,
    e.counterparty ?? '',
    e.upiId ?? '',
    e.bank,
    e.accountLast4 ?? '',
    e.method.name,
  ];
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
