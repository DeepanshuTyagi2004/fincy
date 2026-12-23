import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/async_keep.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_calculator.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/states.dart';
import 'balance_gaps.dart';

/// The open balance gaps (#201), each with its amount to check or edit, Add
/// and Not now, and Import statement to fill them from a bank statement.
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
                  for (final gap in open)
                    _Gap(
                      key: ValueKey('gap-${gap.fromEventId}-${gap.toEventId}'),
                      gap: gap,
                    ),
                  const SizedBox(height: Space.s8),
                  FincyButton(
                    key: const ValueKey('balance-import'),
                    label: l10n.balanceChecksImport,
                    kind: FincyButtonKind.text,
                    onPressed: () => context.push(Routes.statementImport),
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

/// One gap: the account and days, the amount large, and what to do with it.
class _Gap extends ConsumerStatefulWidget {
  const _Gap({super.key, required this.gap});

  final BalanceGap gap;

  @override
  ConsumerState<_Gap> createState() => _GapState();
}

class _GapState extends ConsumerState<_Gap> {
  /// The amount as edited; null keeps the gap's own.
  Paise? _amount;

  Future<void> _edit() async {
    final picked = await showAmountCalculator(
      context,
      initialPaise: (_amount ?? widget.gap.amount).value,
    );
    if (picked == null || picked <= 0 || !mounted) return;
    setState(() => _amount = Paise(picked));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final gap = widget.gap;
    final amount = _amount ?? gap.amount;
    final credit = gap.direction == Direction.credit;
    final soft = FincyType.p.copyWith(color: colors.soft);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.askGapAccount(gap.bank, gap.accountLast4),
            textAlign: TextAlign.center,
            style: soft,
          ),
          Text(
            balanceGapWindow(context, gap, ref.watch(nowProvider)),
            textAlign: TextAlign.center,
            style: soft,
          ),
          const SizedBox(height: Space.s16),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${credit ? '+' : '−'}${formatRupees(amount)}',
              key: const ValueKey('gap-amount'),
              style: FincyType.n74.copyWith(color: colors.text),
            ),
          ),
          Center(
            child: FincyButton(
              key: const ValueKey('gap-edit'),
              label: l10n.balanceEdit,
              icon: Icons.edit_outlined,
              kind: FincyButtonKind.text,
              expand: false,
              onPressed: _edit,
            ),
          ),
          const SizedBox(height: Space.s16),
          Text(
            credit ? l10n.balanceAskReceived : l10n.balanceAskSpent,
            textAlign: TextAlign.center,
            style: FincyType.say26.copyWith(color: colors.text),
          ),
          const SizedBox(height: Space.s8),
          Text(
            l10n.balanceGapMessageWhy,
            textAlign: TextAlign.center,
            style: soft,
          ),
          const SizedBox(height: Space.s24),
          FincyButton(
            key: const ValueKey('gap-add'),
            label: l10n.balanceAddAmount(formatRupees(amount)),
            onPressed: () => context.push(
              Routes.addPrefilled(
                direction: gap.direction,
                amount: amount,
                at: gap.to,
                bank: gap.bank,
                accountLast4: gap.accountLast4,
              ),
            ),
          ),
          const SizedBox(height: Space.s8),
          FincyButton(
            key: const ValueKey('gap-not-now'),
            label: l10n.balanceGapNotNow,
            kind: FincyButtonKind.secondary,
            onPressed: () => dismissBalanceGap(ref, gap),
          ),
        ],
      ),
    );
  }
}
