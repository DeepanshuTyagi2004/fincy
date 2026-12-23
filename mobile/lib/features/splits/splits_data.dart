import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import 'pending_people.dart';
import 'splits_models.dart';
import 'splits_repository.dart';

/// What the Splits tab and the overview both read, so a figure is the same on
/// both. The server's numbers, plus the people kept on this phone.
class SplitsData {
  SplitsData.watch(WidgetRef ref)
    : groups = ref.watch(groupsProvider),
      balances = ref.watch(balancesProvider),
      breakdown = ref.watch(balanceBreakdownProvider),
      pending = ref.watch(pendingPeopleProvider),
      summary = shownSummary(
        ref.watch(balanceSummaryProvider(istYearMonth(ref.watch(nowProvider)))),
      );

  final AsyncValue<List<Group>> groups;
  final AsyncValue<List<Balance>> balances;
  final AsyncValue<List<BalanceBreakdown>> breakdown;
  final AsyncValue<PendingState> pending;

  /// This month's server totals; null while loading or on error.
  final BalanceSummary? summary;

  Object? get serverError => groups.error ?? balances.error;

  bool get serverLoaded => groups.hasValue && balances.hasValue;

  /// Riverpod keeps the last data on an error: not shown (#95).
  List<BalanceBreakdown>? get shownBreakdown =>
      breakdown.hasError ? null : breakdown.value;
}
