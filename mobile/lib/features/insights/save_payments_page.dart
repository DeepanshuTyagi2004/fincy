import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/states.dart';
import '../linked/linked_providers.dart';
import '../transaction/transaction_row.dart';

/// The payments a Save more tip is based on, newest first. The list route has
/// no id filter, so this page lists exactly [ids] with the usual row.
class SavePaymentsPage extends ConsumerWidget {
  const SavePaymentsPage({super.key, required this.ids});

  final Set<int> ids;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(nowProvider);
    Widget fill(Widget state) =>
        SliverFillRemaining(hasScrollBody: true, child: state);
    return FincyScaffold(
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: FincyScreenHeader(title: l10n.savePaymentsTitle),
          ),
          ...ref
              .watch(ledgerProvider)
              .when(
                loading: () => [fill(LoadingState(message: l10n.homeLoading))],
                error: (_, _) => [
                  fill(
                    ErrorState(
                      title: l10n.homeErrorTitle,
                      message: l10n.homeErrorMessage,
                      actionLabel: l10n.homeErrorRetry,
                      onAction: () => ref.invalidate(ledgerProvider),
                    ),
                  ),
                ],
                data: (entries) => _rows(context, entries, now),
              ),
        ],
      ),
    );
  }

  List<Widget> _rows(
    BuildContext context,
    List<LedgerEntry> entries,
    DateTime now,
  ) {
    final l10n = AppLocalizations.of(context);
    final linked = linkedCounts(entries);
    final shown = [
      for (final e in entries)
        if (ids.contains(e.id)) e,
    ];
    if (shown.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: true,
          child: EmptyState(
            title: l10n.savePaymentsEmptyTitle,
            message: l10n.savePaymentsEmptyMessage,
          ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: Space.screen),
        sliver: SliverList.builder(
          itemCount: shown.length,
          itemBuilder: (context, i) => TransactionRow(
            key: ValueKey('txn-row-${shown[i].id}'),
            entry: shown[i],
            now: now,
            linkedCount: linked[shown[i].groupId],
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: SizedBox(height: FincyContentInset.of(context) + Space.s16),
      ),
    ];
  }
}
