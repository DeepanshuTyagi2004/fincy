import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/splits/payment_suggestions.dart' show canSplitOrSettle;

import 'categories.dart';
import 'format.dart';
import 'key_store.dart';
import 'ledger_gate.dart';
import 'subcategories.dart';

/// Overridden at start with the opened engine.
final engineProvider = Provider<FincyEngine>(
  (ref) => throw UnimplementedError('engineProvider must be overridden'),
);

/// The current instant (UTC). Overridden in tests.
final nowProvider = Provider<DateTime>((ref) => DateTime.now().toUtc());

/// The categories the user made. Each read also refreshes
/// [CustomCategories], which the labels and icons are looked up from.
final customCategoriesProvider = StreamProvider<List<CustomCategory>>(
  (ref) => ref.watch(engineProvider).watchCustomCategories().map((all) {
    CustomCategories.replace(all);
    return all;
  }),
  retry: (_, _) => null,
);

/// The subcategories the user made, kept in [CustomSubcategories] as
/// [customCategoriesProvider] keeps the categories.
final customSubcategoriesProvider = StreamProvider<List<CustomSubcategory>>(
  (ref) => ref.watch(engineProvider).watchCustomSubcategories().map((all) {
    CustomSubcategories.replace(all);
    return all;
  }),
  retry: (_, _) => null,
);

/// Whether the ledger is settled: no history run in progress and every
/// transaction classified. Until it is `true`, an on-device total counts some
/// rows at their raw class and is not the real figure (#95). It drives the
/// settled snapshot ([ledgerGateProvider]), [untilSettled] and the progress
/// glow.
final settledProvider = StreamProvider<bool>(
  (ref) => ref.watch(engineProvider).watchSettled(),
  retry: (_, _) => null,
);

/// The settled snapshot behind [ledgerProvider] (#115).
final ledgerGateProvider = Provider<LedgerGate>((ref) {
  final gate = LedgerGate(() => ref.read(engineProvider).watchLedger());
  ref
    ..listen(
      settledProvider,
      (_, next) => gate.settle(next.value == true),
      fireImmediately: true,
    )
    ..onDispose(gate.close);
  return gate;
});

/// Every transaction, newest first, as of the last settled moment: while
/// messages are read it keeps the last settled ledger and changes once, when
/// the read settles (#115, [LedgerGate]). Every on-device total derives from
/// it, so a half-read ledger never reaches a screen.
///
/// No automatic retry: a failure shows the error state and its retry button
/// at once instead of staying in a loading state while Riverpod retries.
final ledgerProvider = StreamProvider<List<LedgerEntry>>(
  (ref) => ref.watch(ledgerGateProvider).watch(),
  retry: (_, _) => null,
);

/// A read is going and there is no settled snapshot to show: the first
/// import (or an empty ledger). Totals show "Reading your messages" then,
/// never a number (#95); otherwise they show the snapshot (#115).
final firstReadProvider = Provider<bool>((ref) {
  ref
    ..watch(settledProvider)
    ..watch(ledgerProvider);
  return ref.watch(ledgerGateProvider).firstRead;
});

/// Completes once the ledger is settled. A provider that reads totals from
/// the engine awaits it after its `ref.watch` calls, so one built (or rebuilt
/// by the clock) during a read never reads half-read rows; the settled
/// [ledgerProvider] rebuilds it with the new numbers.
Future<void> untilSettled(Ref ref) {
  if (ref.read(settledProvider).value == true) return Future.value();
  final settled = Completer<void>();
  ref.listen(settledProvider, (_, next) {
    if (next.value == true && !settled.isCompleted) settled.complete();
  });
  return settled.future;
}

/// [live] without what it gives while messages are read: values that arrive
/// during a read are dropped, so a provider that already has a value keeps it
/// until the read settles (#115). One first built during a read has no value
/// yet and stays loading until the settle. A provider using it also watches
/// [ledgerProvider], whose one step at the settle rebuilds it with a fresh
/// read, or (like `categoryQuestionsProvider`) invalidates itself when
/// [settledProvider] turns true.
Stream<T> whileSettled<T>(Ref ref, Stream<T> live) =>
    live.where((_) => ref.read(settledProvider).value == true);

/// The behaviour patterns Fincy noticed, with the user's answers (never the
/// dismissed ones), as of the last settled moment (#115). No automatic retry,
/// like [ledgerProvider].
final patternsProvider = StreamProvider<List<PatternCandidate>>((ref) {
  ref.watch(ledgerProvider);
  return whileSettled(ref, ref.watch(engineProvider).watchPatterns());
}, retry: (_, _) => null);

/// Where the first-run flag and the keys live. Overridden at start.
final keyStoreProvider = Provider<KeyStore>(
  (ref) => throw UnimplementedError('keyStoreProvider must be overridden'),
);

typedef YearMonth = ({int year, int month});

/// The IST calendar month of [nowUtc], the key for [monthSummaryProvider].
YearMonth istYearMonth(DateTime nowUtc) {
  final ist = istNow(nowUtc);
  return (year: ist.year, month: ist.month);
}

/// Month totals; recomputed when the settled ledger changes.
///
/// Widgets watch it directly. Do not wrap it in another provider (such as one
/// that watches its `.future`): a ledger change while the screen is paused
/// under a pushed route would then make Riverpod 3.3 schedule a refresh in
/// the middle of a build when the screen resumes (COMMON_FOOTSHOTS.md).
final monthSummaryProvider = FutureProvider.family<MonthSummary, YearMonth>((
  ref,
  month,
) async {
  ref.watch(ledgerProvider);
  final engine = ref.watch(engineProvider);
  await untilSettled(ref);
  return engine.monthSummary(month.year, month.month);
});

/// The three newest spend entries that can be split (the swipe's rule, so not
/// ones already split or settled), for the chooser. Transfers, card bills,
/// rows to review and excluded rows are not payments worth splitting, and
/// which rows are those is known only from a settled ledger, so during the
/// first read (and while loading or on error) there is no list.
final recentDebitsProvider = Provider<AsyncValue<List<LedgerEntry>>>((ref) {
  if (ref.watch(firstReadProvider)) return const AsyncLoading();
  return ref
      .watch(ledgerProvider)
      .whenData(
        (entries) => entries
            .where(
              (e) =>
                  e.ledgerClass == LedgerClass.spend &&
                  canSplitOrSettle(e, direction: Direction.debit),
            )
            .take(3)
            .toList(),
      );
});

/// Whether ambient motion (the hero sculpture's drift) runs. Overridden off
/// in tests, where an endless animation would stop `pumpAndSettle`.
final ambientMotionProvider = Provider<bool>((ref) => true);
