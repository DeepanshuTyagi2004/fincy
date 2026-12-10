import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/clock.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../sorting/sorting_providers.dart';

/// Today's payments (IST) the user has not handled, in deck order. Empty
/// during the first read, and it never shows rows from a read that is still
/// going: same pattern as [categoryQuestionsProvider].
final todayPaymentsProvider = StreamProvider<List<TodayPayment>>((ref) {
  if (ref.watch(firstReadProvider)) {
    return Stream.value(const <TodayPayment>[]);
  }
  ref.listen(settledProvider, (prev, next) {
    if (prev?.value != true && next.value == true) ref.invalidateSelf();
  });
  return whileSettled(
    ref,
    ref
        .watch(engineProvider)
        .watchTodayPayments(now: ref.watch(clockSourceProvider)),
  );
}, retry: (_, _) => null);

/// At each IST midnight the day changes: today's payments are yesterday's,
/// so an unsorted one leaves the Today deck and joins Just paid. This
/// re-reads both lists then. It lives while Home watches it; the timer is
/// cancelled when it goes.
final todayRolloverProvider = Provider.autoDispose<void>((ref) {
  final now = ref.watch(clockSourceProvider)();
  final timer = Timer(nextIstMidnightUtc(now).difference(now), () {
    ref.invalidate(categoryQuestionsProvider);
    ref.invalidate(todayPaymentsProvider);
    ref.invalidateSelf();
  });
  ref.onDispose(timer.cancel);
});
