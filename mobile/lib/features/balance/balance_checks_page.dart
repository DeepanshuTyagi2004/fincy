import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/async_keep.dart';
import '../../app/routes.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/states.dart';
import '../profile/settings_pages.dart' show SettingsSections;
import 'balance_gaps.dart';

/// Every open balance gap, newest first, each with Add it and Not now, and
/// Import statement to fill them from a bank statement instead.
class BalanceChecksPage extends ConsumerWidget {
  const BalanceChecksPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final gaps = ref.watch(balanceGapsProvider);
    return FincyScaffold(
      body: Column(
        children: [
          FincyScreenHeader(title: l10n.balanceChecksTitle),
          Expanded(
            child: gaps.whenKept(
              loading: () => LoadingState(message: l10n.homeLoading),
              error: (_, _) => ErrorState(
                title: l10n.homeErrorTitle,
                message: l10n.homeErrorMessage,
                actionLabel: l10n.homeErrorRetry,
                onAction: () => ref.invalidate(balanceGapsProvider),
                pinAction: true,
              ),
              data: (open) => ListView(
                padding: EdgeInsets.fromLTRB(
                  Space.screen,
                  Space.s16,
                  Space.screen,
                  FincyContentInset.of(context) + Space.s16,
                ),
                children: [
                  if (open.isEmpty)
                    EmptyState(
                      title: l10n.balanceChecksEmptyTitle,
                      message: l10n.balanceChecksEmpty,
                    ),
                  for (final gap in open) ...[
                    _GapRow(gap: gap),
                    const SizedBox(height: Space.s12),
                  ],
                  FincyButton(
                    key: const ValueKey('balance-import'),
                    label: l10n.balanceChecksImport,
                    kind: FincyButtonKind.outline,
                    onPressed: () => context.push(
                      Routes.settingsOf(SettingsSections.statementImport),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GapRow extends ConsumerWidget {
  const _GapRow({required this.gap});

  final BalanceGap gap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return FincyCard(
      padding: FincyCard.inset,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(balanceGapMessage(l10n, gap), style: text.bodyMedium),
          const SizedBox(height: Space.s4),
          Text(balanceGapWindow(context, gap), style: text.bodySmall),
          const SizedBox(height: Space.s12),
          GapActions(
            onAdd: () => addBalanceGap(context, gap),
            onNotNow: () => dismissBalanceGap(ref, gap),
          ),
        ],
      ),
    );
  }
}

/// Add it and Not now, side by side, stacked at a large text size.
class GapActions extends StatelessWidget {
  const GapActions({super.key, required this.onAdd, required this.onNotNow});

  final VoidCallback onAdd;
  final VoidCallback onNotNow;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final add = FincyButton(
      label: l10n.balanceGapAdd,
      kind: FincyButtonKind.secondary,
      onPressed: onAdd,
    );
    final notNow = FincyButton(
      label: l10n.balanceGapNotNow,
      kind: FincyButtonKind.text,
      onPressed: onNotNow,
    );
    if (stackButtons(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          add,
          const SizedBox(height: Space.s8),
          notNow,
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: add),
        const SizedBox(width: Space.s12),
        Expanded(child: notNow),
      ],
    );
  }
}
