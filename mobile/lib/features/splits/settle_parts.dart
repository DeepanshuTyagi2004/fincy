import 'dart:math' show max, min;

import 'package:fincy_engine/fincy_engine.dart' show LedgerEntry, Paise;

/// How one part of a settle-up was paid: from a payment Fincy has, in cash, or
/// by a payment Fincy did not catch (written down only).
enum PartKind { payment, cash, upi, bank }

/// One part of a settle-up. Only the phone knows which payments were used: the
/// server is told the total and, for parts that are not payments, the note.
class SettlePart {
  const SettlePart(this.kind, this.paise, [this.payment]);

  final PartKind kind;
  final int paise;

  /// Set for [PartKind.payment].
  final LedgerEntry? payment;

  SettlePart withPaise(int paise) => SettlePart(kind, paise, payment);
}

/// How much of [e] can still go to a settle-up.
int settleLeftPaise(LedgerEntry e) =>
    max(0, e.paidAmount.value - (e.settledPaise?.value ?? 0));

int partsTotal(Iterable<SettlePart> parts) =>
    parts.fold(0, (sum, p) => sum + p.paise);

/// [parts] cut down to [due], taking from the last ones first.
List<SettlePart> trimParts(List<SettlePart> parts, int due) {
  var over = partsTotal(parts) - due;
  final kept = <SettlePart>[];
  for (final part in parts.reversed) {
    final cut = max(0, min(over, part.paise));
    over -= cut;
    if (part.paise > cut) kept.add(part.withPaise(part.paise - cut));
  }
  return kept.reversed.toList();
}

/// The parts of each payment in [parts], by payment id, for the engine.
Map<int, Paise> paymentParts(Iterable<SettlePart> parts) => {
  for (final p in parts)
    if (p.payment case final payment?) payment.id: Paise(p.paise),
};

/// The parts after the user picks [chosen]: parts that are not payments stay,
/// and each new payment takes what is still to cover, at most what is left of
/// it (all that is left once covered). Kept payments keep their amount, and
/// grow only if [target] is still not covered, up to what is left of them.
/// [held]: what the settle-up being changed already uses of each payment.
List<SettlePart> takePayments(
  List<SettlePart> parts,
  List<LedgerEntry> chosen, {
  required int target,
  Map<int, int> held = const {},
}) {
  final ids = {for (final e in chosen) e.id};
  final kept = [
    for (final p in parts)
      if (p.payment == null || ids.contains(p.payment!.id)) p,
  ];
  final old = kept.length;
  for (final e in chosen) {
    if (kept.any((p) => p.payment?.id == e.id)) continue;
    final need = target - partsTotal(kept);
    final left = settleLeftPaise(e) + (held[e.id] ?? 0);
    kept.add(
      SettlePart(PartKind.payment, need > 0 ? min(need, left) : left, e),
    );
  }
  for (var i = 0; i < old; i++) {
    final payment = kept[i].payment;
    if (payment == null) continue;
    final room =
        settleLeftPaise(payment) + (held[payment.id] ?? 0) - kept[i].paise;
    final more = min(target - partsTotal(kept), room);
    if (more > 0) kept[i] = kept[i].withPaise(kept[i].paise + more);
  }
  return kept;
}
