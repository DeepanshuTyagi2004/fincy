import 'package:fincy_engine/fincy_engine.dart' show splitPick;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/clock.dart';
import '../../app/import_controller.dart' show hostApiProvider;
import '../../app/providers.dart';
import '../today/answer_today.dart';

/// Applies the Yes taps made on payment notifications and not yet applied.
///
/// Each tap carries a ledger id and the category the button showed. It is
/// written exactly as the Today deck's right swipe writes it (with that
/// payment's default scope) only while the payment is still one of today's
/// unhandled payments and the answer still equals [todayAnswerOf]; any other
/// tap (handled in the app meanwhile, or the suggestion changed) is dropped,
/// and the payment stays in the deck. A tap leaves the native queue only once
/// it is applied or dropped ([FincyHostApi.ackAlertAccepts]): one that fails
/// stays queued for the next catch-up and the others still run. True when
/// anything was written.
Future<bool> applyAlertAccepts(Ref ref) async {
  final host = ref.read(hostApiProvider);
  final accepts = await host.pendingAlertAccepts();
  if (accepts.isEmpty) return false;
  final engine = ref.read(engineProvider);
  final now = ref.read(clockSourceProvider)();
  final plan = await engine.alertPlan(now: () => now);
  var wrote = false;
  for (final accept in accepts) {
    try {
      final p = plan.show.where((t) => t.entry.id == accept.txnId).firstOrNull;
      // A notification posted before subcategories carries the main category
      // of a sorted payment: it confirms what the payment has now.
      final category =
          p != null &&
              p.sorted &&
              accept.category == splitPick(p.entry.pick).category
          ? p.entry.pick
          : accept.category;
      if (p != null && todayAnswerOf(p) == category) {
        await writeTodayAnswer(
          engine,
          p,
          category,
          always: p.question.rulePattern != null,
        );
        wrote = true;
      }
      await host.ackAlertAccepts([accept]);
    } on Object {
      // Never logged. Left queued: retried by the next catch-up, and dropped
      // as stale once the payment has left today.
    }
  }
  return wrote;
}
