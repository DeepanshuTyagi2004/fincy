import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';

/// More new entries than this at once is a catch-up import, not a payment:
/// no ripple.
const rippleMaxBatch = 5;

/// New ledger entries that just arrived, newest first.
class RippleEvent {
  RippleEvent(this.entries) : at = DateTime.now();

  final List<LedgerEntry> entries;

  /// When the entries arrived, on the device clock.
  final DateTime at;

  Set<int> get ids => {for (final e in entries) e.id};
}

/// One event whenever new entries reach the ledger (found by diffing each
/// ledger emission against the ids already seen). The first emission only
/// records what exists. Consumers (Home's orb, week strip and recent row; the
/// inbox) listen and pulse in turn, each `FincyDurations.rippleStep` after the
/// one before. Insights and Budgets need no hook: they re-read the engine's
/// streams.
final moneyRippleProvider = StreamProvider<RippleEvent>((ref) {
  final controller = StreamController<RippleEvent>();
  Set<int>? seen;
  ref.listen(ledgerProvider, (_, next) {
    final entries = next.value;
    if (entries == null) return;
    final known = seen;
    seen = {for (final e in entries) e.id};
    if (known == null) return;
    final fresh = entries.where((e) => !known.contains(e.id)).toList();
    if (fresh.isEmpty || fresh.length > rippleMaxBatch) return;
    controller.add(RippleEvent(fresh));
  }, fireImmediately: true);
  ref.onDispose(controller.close);
  return controller.stream;
});
