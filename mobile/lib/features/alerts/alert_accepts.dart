import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/clock.dart';
import '../../app/import_controller.dart' show hostApiProvider;
import '../../app/providers.dart';
import '../today/answer_today.dart';

/// Applies the Yes taps made on payment notifications since the last call.
///
/// Each tap carries a ledger id and the category the button showed. It is
/// written exactly as the Today deck's right swipe writes it (with that
/// payment's default scope) only while the payment is still one of today's
/// unhandled payments and the answer still equals [todayAnswerOf]; any other
/// tap (handled in the app meanwhile, or the suggestion changed) is dropped,
/// and the payment stays in the deck. True when anything was written.
Future<bool> applyAlertAccepts(Ref ref) async {
  final accepts = await ref.read(hostApiProvider).takeAlertAccepts();
  if (accepts.isEmpty) return false;
  final engine = ref.read(engineProvider);
  final now = ref.read(clockSourceProvider)();
  final plan = await engine.alertPlan(now: () => now);
  var wrote = false;
  for (final accept in accepts) {
    final p = plan.show.where((t) => t.entry.id == accept.txnId).firstOrNull;
    if (p == null || todayAnswerOf(p) != accept.category) continue;
    await writeTodayAnswer(
      engine,
      p,
      accept.category,
      always: p.question.rulePattern != null,
    );
    wrote = true;
  }
  return wrote;
}
