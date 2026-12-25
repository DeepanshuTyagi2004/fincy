import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../widgets/morph.dart';
import '../../app/async_keep.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_calculator.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/list_search.dart';
import '../../widgets/search_field.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/states.dart';
import '../profile/ledger_insights.dart';
import 'balance_gaps.dart';
import '../../widgets/list_row.dart';
import '../../widgets/section_header.dart';
import '../../widgets/poster_text.dart';

/// The open balance gaps (#201), each with its amount to check or edit, Add
/// and Not now, and Import statement to fill them from a bank statement.
class BalanceChecksPage extends ConsumerStatefulWidget {
  const BalanceChecksPage({super.key});

  @override
  ConsumerState<BalanceChecksPage> createState() => _BalanceChecksPageState();
}

class _BalanceChecksPageState extends ConsumerState<BalanceChecksPage> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// What a gap shows, to search by.
  String _gapText(AppLocalizations l10n, BalanceGap gap) => [
    l10n.askGapAccount(gap.bank, gap.accountLast4),
    balanceGapWindow(context, gap, ref.read(nowProvider)),
    '${gap.direction == Direction.credit ? '+' : '−'}'
        '${formatRupees(gap.amount)}',
  ].join(' ');

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final gaps = ref.watch(balanceGapsProvider);
    return FincyScaffold(
      body: Column(
        children: [
          FincyScreenHeader(title: l10n.balanceChecksTitle),
          Expanded(
            child: Builder(
              builder: (context) {
                final body = gaps.whenKept(
                  loading: () => LoadingState(message: l10n.homeLoading),
                  error: (_, _) => ErrorState(
                    title: l10n.homeErrorTitle,
                    message: l10n.homeErrorMessage,
                    actionLabel: l10n.homeErrorRetry,
                    onAction: () => ref.invalidate(balanceGapsProvider),
                    pinAction: true,
                  ),
                  data: (open) {
                    final import = FincyButton(
                      key: const ValueKey('balance-import'),
                      label: l10n.balanceChecksImport,
                      kind: FincyButtonKind.secondary,
                      onPressed: () => context.push(Routes.statementImport),
                    );
                    final padding = EdgeInsets.fromLTRB(
                      Space.screen,
                      Space.s16,
                      Space.screen,
                      FincyContentInset.of(context) + Space.s16,
                    );
                    if (open.isNotEmpty) {
                      final query = _search.text.trim();
                      final shown = query.isEmpty
                          ? open
                          : [
                              for (final gap in open)
                                if (matchesSearch(_gapText(l10n, gap), query))
                                  gap,
                            ];
                      return ListView(
                        padding: padding,
                        children: [
                          if (open.length >= ListSearch.defaultMinimum ||
                              query.isNotEmpty) ...[
                            FincySearchField(
                              fieldKey: const ValueKey('list-search'),
                              controller: _search,
                              hint: l10n.listSearchHint,
                              onChanged: (_) => setState(() {}),
                            ),
                            const SizedBox(height: Space.s24),
                          ],
                          if (shown.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: Space.s24,
                              ),
                              child: Semantics(
                                liveRegion: true,
                                child: Text(
                                  l10n.listSearchNone(query),
                                  key: const ValueKey('list-search-none'),
                                  textAlign: TextAlign.center,
                                  style: FincyType.p.copyWith(
                                    color: context.fincyColors.soft,
                                  ),
                                ),
                              ),
                            ),
                          for (final gap in shown)
                            _Gap(
                              key: ValueKey(
                                'gap-${gap.fromEventId}-${gap.toEventId}',
                              ),
                              gap: gap,
                            ),
                          const SizedBox(height: Space.s8),
                          import,
                        ],
                      );
                    }
                    // Nothing to fix: what was looked at, and the button below.
                    return CustomScrollView(
                      slivers: [
                        SliverPadding(
                          padding: padding.copyWith(bottom: 0),
                          sliver: SliverList.list(
                            children: [
                              Semantics(
                                header: true,
                                child: PosterText(
                                  l10n.balanceChecksEmptyTitle,
                                  style: FincyType.say34.copyWith(
                                    color: context.fincyColors.text,
                                  ),
                                ),
                              ),
                              const SizedBox(height: Space.s8),
                              Text(
                                l10n.balanceChecksEmpty,
                                style: FincyType.p.copyWith(
                                  color: context.fincyColors.soft,
                                ),
                              ),
                              const SizedBox(height: Space.s24),
                              const _Accounts(),
                            ],
                          ),
                        ),
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Padding(padding: padding, child: import),
                          ),
                        ),
                      ],
                    );
                  },
                );
                return Morph(
                  fill: true,
                  child: KeyedSubtree(
                    key: ValueKey(body.runtimeType),
                    child: body,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// The bank accounts Fincy has payments of. Nothing without any.
class _Accounts extends ConsumerWidget {
  const _Accounts();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // The accounts the Bank accounts page lists, counted the same way.
    final accounts = bankAccounts(
      ref.watch(ledgerProvider).value ?? const <LedgerEntry>[],
    );
    if (accounts.isEmpty) return const SizedBox.shrink();
    // No balance to show is not a mistake: the row then says so.
    final balances = ref.watch(accountBalancesProvider).value;
    final colors = context.fincyColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: l10n.balanceByAccount),
        for (final account in accounts)
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: colors.line)),
            ),
            child: _AccountRow(
              key: ValueKey('account-${account.bank}-${account.last4}'),
              account: account,
              balances: balances,
              accounts: accounts,
            ),
          ),
      ],
    );
  }
}

/// One account: its payments and, when a message gave one, its balance.
class _AccountRow extends StatelessWidget {
  const _AccountRow({
    super.key,
    required this.account,
    required this.balances,
    required this.accounts,
  });

  final BankAccount account;

  /// Keyed by the exact mask of the message; null while unread.
  final Map<(String, String), Paise>? balances;
  final List<BankAccount> accounts;

  /// Whether the balance read under [mask] is this account's: its own mask, or
  /// a shorter or longer one that fits no other account of the bank.
  bool _isOwn(String mask) =>
      mask == account.last4 ||
      sameAccount(mask, account.last4) &&
          accounts
                  .where(
                    (a) =>
                        a.bank == account.bank && sameAccount(a.last4, mask),
                  )
                  .length ==
              1;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final last4 = account.last4;
    // The newest last, so it wins over an older one under another mask.
    final balance = balances?.entries
        .where((b) => b.key.$1 == account.bank && _isOwn(b.key.$2))
        .lastOrNull
        ?.value;
    return ListRow(
      title: last4 == null
          ? account.bank
          : l10n.askGapAccount(account.bank, last4),
      subtitle: balances == null || balance != null
          ? l10n.askPayments(account.payments)
          : l10n.balanceNoneInMessages,
      trailing: balance == null ? null : AmountText(balance),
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
          PosterText(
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
