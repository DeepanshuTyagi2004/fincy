import '../classify/merchants.dart' show cleanPayee;
import '../domain/money.dart';

/// A scan may match a payment this long after it.
const scanMatchWindow = Duration(minutes: 30);

/// SMS times can be minute-precision, so a payment may read this much earlier
/// than the scan.
const scanMatchGrace = Duration(seconds: 60);

/// A scan that matched nothing is ignored after this long.
const scanExpiry = Duration(hours: 2);

/// Scan rows older than this are deleted.
const scanRetention = Duration(days: 90);

/// One stored scan, as the matcher reads it.
final class ScanIntent {
  const ScanIntent({
    required this.id,
    required this.payeeAddress,
    required this.scannedAt,
    this.payeeName,
    this.amount,
    this.matchedTxnId,
  });

  final int id;
  final String payeeAddress;
  final String? payeeName;
  final Paise? amount;
  final DateTime scannedAt;
  final int? matchedTxnId;
}

/// A debit that counts as spend, which a scan may claim.
final class ScanCandidate {
  const ScanCandidate({
    required this.id,
    required this.amount,
    required this.at,
    this.upiId,
    this.counterparty,
  });

  final int id;
  final Paise amount;
  final DateTime at;
  final String? upiId;
  final String? counterparty;
}

/// Pairs scans with payments: scan id to transaction id.
///
/// A payment matches a scan when it falls from [scanMatchGrace] before to
/// [scanMatchWindow] after it
/// and either its UPI ID equals the scan's (any case), or its payee name and
/// the scan's, cleaned to at least 3 characters, are equal or one starts the
/// other and the amount
/// agrees whenever the scan fixed one. A scan takes the nearest later
/// payment, a payment serves one scan, and scans are served oldest first. A
/// scan that has no stored match and is older than [scanExpiry] is skipped.
Map<int, int> matchScans(
  List<ScanIntent> intents,
  List<ScanCandidate> candidates, {
  required DateTime nowUtc,
}) {
  final taken = <int>{};
  final matches = <int, int>{};
  final ordered = [...intents]
    ..sort((a, b) {
      final byTime = a.scannedAt.compareTo(b.scannedAt);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });
  for (final scan in ordered) {
    final expired =
        scan.matchedTxnId == null &&
        nowUtc.difference(scan.scannedAt) > scanExpiry;
    if (expired) continue;
    final start = scan.scannedAt.subtract(scanMatchGrace);
    final end = scan.scannedAt.add(scanMatchWindow);
    ScanCandidate? best;
    for (final c in candidates) {
      if (taken.contains(c.id) || c.at.isBefore(start)) continue;
      if (c.at.isAfter(end) || !_fits(scan, c)) continue;
      if (best == null ||
          c.at.isBefore(best.at) ||
          (c.at == best.at && c.id < best.id)) {
        best = c;
      }
    }
    if (best != null) {
      taken.add(best.id);
      matches[scan.id] = best.id;
    }
  }
  return matches;
}

const _minName = 3;

bool _fits(ScanIntent scan, ScanCandidate c) {
  final upi = c.upiId;
  if (upi != null && upi.toLowerCase() == scan.payeeAddress.toLowerCase()) {
    return true;
  }
  final amount = scan.amount;
  if (amount != null && amount.value != c.amount.value) return false;
  final scanName = scan.payeeName;
  final name = c.counterparty;
  if (scanName == null || name == null) return false;
  final a = cleanPayee(scanName);
  final b = cleanPayee(name);
  return a.length >= _minName &&
      b.length >= _minName &&
      (a.startsWith(b) || b.startsWith(a));
}
