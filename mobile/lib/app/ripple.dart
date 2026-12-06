import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'clock.dart';
import 'providers.dart';

/// More new entries than this at once is a catch-up import, not a payment:
/// no ripple.
const rippleMaxBatch = 5;

/// An entry counts as a live payment only if it happened within this long of
/// now; an older one arriving is a backfill.
const rippleFreshWindow = Duration(minutes: 10);

/// New ledger entries that just arrived, newest first.
class RippleEvent {
  const RippleEvent(this.entries, this.at);

  final List<LedgerEntry> entries;

  /// When the entries arrived, on the app clock ([clockSourceProvider]).
  final DateTime at;

  Set<int> get ids => {for (final e in entries) e.id};
}

/// One event whenever new entries reach the ledger (found by diffing each
/// ledger emission against the ids already seen). Only entries that are also
/// newer than every entry seen before and within [rippleFreshWindow] of the
/// clock count, so a backfill of old messages stays quiet. The first emission
/// only records what exists. Consumers (Home's orb, week strip and recent row; the
/// inbox) listen and pulse in turn, each `FincyDurations.rippleStep` after the
/// one before. Insights and Budgets need no hook: they re-read the engine's
/// streams.
final moneyRippleProvider = StreamProvider<RippleEvent>((ref) {
  final controller = StreamController<RippleEvent>();
  Set<int>? seen;
  DateTime? latest;
  ref.listen(ledgerProvider, (_, next) {
    final entries = next.value;
    if (entries == null) return;
    final known = seen;
    final newest = latest;
    seen = {for (final e in entries) e.id};
    for (final e in entries) {
      if (latest == null || e.occurredAt.isAfter(latest!)) {
        latest = e.occurredAt;
      }
    }
    if (known == null) return;
    final now = ref.read(clockSourceProvider)();
    final fresh = entries
        .where(
          (e) =>
              !known.contains(e.id) &&
              (newest == null || e.occurredAt.isAfter(newest)) &&
              now.difference(e.occurredAt) <= rippleFreshWindow,
        )
        .toList();
    if (fresh.isEmpty || fresh.length > rippleMaxBatch) return;
    controller.add(RippleEvent(fresh, now));
  }, fireImmediately: true);
  ref.onDispose(controller.close);
  return controller.stream;
});
