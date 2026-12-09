import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/async_keep.dart';
import '../../app/auth/entitlement.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/locked_card.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/states.dart';
import '../linked/linked_providers.dart';
import '../transactions/transaction_filter.dart' show freeHistoryStartUtc;
import '../transaction/transaction_row.dart';

/// The payments a Save more tip, habit or pattern is based on, newest first.
/// The list route has no id filter, so this page lists exactly [ids] with the
/// usual row. [title] is the card's name; null shows the default heading.
class SavePaymentsPage extends ConsumerWidget {
  const SavePaymentsPage({super.key, required this.ids, this.title});

  final Set<int> ids;
  final String? title;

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
            child: FincyScreenHeader(title: title ?? l10n.savePaymentsTitle),
          ),
          ...ref
              .watch(ledgerProvider)
              .whenKept(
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
                data: (entries) => _rows(
                  context,
                  entries,
                  now,
                  ref.watch(entitlementProvider).premium,
                ),
              ),
        ],
      ),
    );
  }

  List<Widget> _rows(
    BuildContext context,
    List<LedgerEntry> entries,
    DateTime now,
    bool premium,
  ) {
    final l10n = AppLocalizations.of(context);
    final linked = linkedCounts(entries);
    // Free keeps the same recent window as Transactions and the calendar.
    final cutoff = freeHistoryStartUtc(now);
    final tip = [
      for (final e in entries)
        if (ids.contains(e.id)) e,
    ];
    final shown = premium
        ? tip
        : [
            for (final e in tip)
              if (!e.occurredAt.isBefore(cutoff)) e,
          ];
    final locked = shown.length != tip.length;
    if (shown.isEmpty && !locked) {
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
          itemCount: shown.length + (locked ? 1 : 0),
          itemBuilder: (context, i) {
            if (i == shown.length) {
              return Padding(
                padding: const EdgeInsets.only(top: Space.s16),
                child: LockedCard(
                  title: l10n.transactionsLockedTitle,
                  benefit: l10n.transactionsLockedBenefit,
                  onUnlock: () => context.push(Routes.paywall),
                ),
              );
            }
            return TransactionRow(
              key: ValueKey('txn-row-${shown[i].id}'),
              entry: shown[i],
              now: now,
              linkedCount: linked[shown[i].groupId],
            );
          },
        ),
      ),
      SliverToBoxAdapter(
        child: SizedBox(height: FincyContentInset.of(context) + Space.s16),
      ),
    ];
  }
}
