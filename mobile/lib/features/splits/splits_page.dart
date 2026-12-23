import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/catch_up.dart';
import '../../app/refresh_actions.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_refresh.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/entrance.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/fincy_segmented.dart';
import '../../widgets/states.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import 'pending_people.dart';
import 'split_drawer.dart';
import 'split_form.dart' show SplitNewArgs;
import 'split_snapshot.dart';
import 'group_avatar.dart';
import 'invites_card.dart';
import 'splits_models.dart';
import 'splits_overview.dart';
import 'splits_repository.dart';
import 'splits_widgets.dart';

/// The Splits tab: what the user gets back and owes, groups and people.
/// Groups and balances come from the server; people not on Fincy yet are read
/// from this device and shown as pending.
class SplitsPage extends ConsumerWidget {
  const SplitsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final groups = ref.watch(groupsProvider);
    final balances = ref.watch(balancesProvider);
    final breakdown = ref.watch(balanceBreakdownProvider);
    final pending = ref.watch(pendingPeopleProvider);
    final month = istYearMonth(ref.watch(nowProvider));
    final summary = shownSummary(ref.watch(balanceSummaryProvider(month)));
    final owedToYou = owedToYouTotal(summary, pending.value);
    // Opening Splits fills the saved copy the next popup draws from.
    ref.listen(splitDataProvider, (_, _) {});

    final serverError = groups.error ?? balances.error;
    final serverLoaded = groups.hasValue && balances.hasValue;
    final Widget body;
    if (!pending.hasValue) {
      body = pending.hasError
          ? ErrorState(
              title: l10n.splitsErrorTitle,
              message: l10n.splitsErrorMessage,
              actionLabel: l10n.splitsErrorRetry,
              onAction: () => ref.invalidate(pendingPeopleProvider),
            )
          : LoadingState(message: l10n.splitsLoading);
    } else if (!serverLoaded && pending.requireValue.members.isEmpty) {
      // Nothing on this device to show on its own.
      body = serverError == null
          ? LoadingState(message: l10n.splitsLoading)
          : networkErrorStateFor(
              serverError,
              onRetry: () => refreshSplits(ref),
              fallbackTitle: l10n.splitsErrorTitle,
              fallbackMessage: l10n.splitsErrorMessage,
            );
    } else {
      body = _Content(
        groups: groups.value,
        balances: balances.value,
        // Riverpod keeps the last data on an error: not shown (#95).
        breakdown: breakdown.hasError ? null : breakdown.value,
        serverError: serverError,
        breakdownError: breakdown.error,
        pending: pending.requireValue,
        summary: summary,
        owedToYou: owedToYou,
        onRetry: () => refreshSplits(ref),
        onRefresh: () async {
          refreshSplits(ref);
          await ref.read(catchUpProvider).pull();
        },
        onHardRefresh: () => hardRefreshWithNote(context, ref),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(
            left: Space.screen,
            top: Space.s16,
            right: Space.screen,
          ),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    l10n.tabSplits,
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                ),
              ),
              FincyCard(
                radius: Radii.pill,
                child: SizedBox.square(
                  dimension: Space.minTarget,
                  child: IconButton(
                    tooltip: l10n.splitsAdd,
                    icon: const Icon(Icons.add_rounded),
                    onPressed: () =>
                        showSplitDrawer(context, const SplitNewArgs()),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: body is _Content
              ? ScrollEdgeFade(child: body)
              // Centred in what the floating nav bar leaves visible.
              : Padding(
                  padding: EdgeInsets.only(
                    bottom: FincyContentInset.of(context),
                  ),
                  child: body,
                ),
        ),
      ],
    );
  }
}

class _Content extends StatefulWidget {
  const _Content({
    required this.groups,
    required this.balances,
    required this.breakdown,
    required this.breakdownError,
    required this.serverError,
    required this.pending,
    required this.summary,
    required this.owedToYou,
    required this.onRetry,
    required this.onRefresh,
    required this.onHardRefresh,
  });

  /// Null until the server part has loaded: the device part shows without it.
  final List<Group>? groups;
  final List<Balance>? balances;

  /// The Overview rows' server part; null until loaded and after an error.
  final List<BalanceBreakdown>? breakdown;
  final Object? breakdownError;
  final Object? serverError;
  final PendingState pending;

  /// This month's server totals; null while loading or on error.
  final BalanceSummary? summary;

  /// Owed to you with the device-only people; null until both loaded.
  final int? owedToYou;
  final VoidCallback onRetry;

  /// Pull to refresh: the server part again, and a message catch-up (#115).
  final RefreshCallback onRefresh;

  /// Deep pull: the whole-inbox read with a note (#124).
  final RefreshCallback onHardRefresh;

  @override
  State<_Content> createState() => _ContentState();
}

class _ContentState extends State<_Content> {
  /// The chosen tab; Groups first.
  int? _tab;

  /// One group row's balance, people kept on this phone included.
  Widget _groupBalance(List<BalanceBreakdown> breakdown, String groupId) {
    final local = [
      for (final m in widget.pending.inGroup(groupId)) widget.pending.net(m.id),
    ];
    return _GroupBalance(
      net: local.fold(groupNet(breakdown, groupId), (a, n) => a + n),
      cancelsOut:
          local.any((n) => n != 0) ||
          breakdown.any(
            (b) => b.parts.any((p) => p.groupId == groupId && p.netPaise != 0),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final groups = widget.groups;
    final balances = widget.balances;
    final pending = widget.pending;
    final summary = widget.summary;
    // Only the device part loaded: its people, with the note above and no tabs.
    final deviceOnly = groups == null || balances == null;
    final tab = deviceOnly ? 1 : _tab ?? 0;
    // The combined total needs both parts. Without the server part the total
    // is the device part alone, with a note saying so.
    // The shared figure (the Home chip reads it too); a dash until it loads,
    // so the two screens never disagree.
    final nets = [
      for (final b in balances ?? const <Balance>[]) b.netPaise,
      for (final m in pending.members) pending.net(m.id),
    ];
    final deviceOwe = [
      for (final m in pending.members) pending.net(m.id),
    ].where((n) => n < 0).fold<int>(0, (a, n) => a - n);
    final owe = summary == null
        ? nets.where((n) => n < 0).fold<int>(0, (a, n) => a - n)
        : summary.youOwe + deviceOwe;
    final empty =
        groups != null &&
        balances != null &&
        groups.isEmpty &&
        balances.isEmpty &&
        pending.members.isEmpty;

    return FincyRefresh(
      onRefresh: widget.onRefresh,
      onHardRefresh: widget.onHardRefresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          Space.screen,
          Space.s16,
          Space.screen,
          FincyContentInset.of(context) + Space.s16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const InvitesCard(),
            Entrance(
              index: 0,
              child: _Summary(
                // Someone owes something, even when the net is zero.
                open: nets.any((n) => n != 0),
                owed: widget.owedToYou,
                owe: owe,
                lent: summary?.lentThisMonth,
              ),
            ),
            if (groups == null || balances == null) ...[
              const SizedBox(height: Space.s8),
              Text(
                widget.serverError == null
                    ? l10n.splitsLoading
                    : l10n.splitsDeviceOnlyNote,
                style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                  color: context.fincyColors.text2,
                ),
              ),
              if (widget.serverError != null) ...[
                const SizedBox(height: Space.s16),
                ServerPartNotice(
                  error: widget.serverError!,
                  onRetry: widget.onRetry,
                ),
              ],
            ],
            const SizedBox(height: Space.s16),
            if (!deviceOnly) ...[
              FincySegmented(
                keyPrefix: 'splits-tab',
                labels: [l10n.splitsGroups, l10n.splitsOverview],
                selected: tab,
                onChanged: (i) => setState(() => _tab = i),
              ),
              const SizedBox(height: Space.s16),
            ],
            if (tab == 1)
              SplitsOverview(
                breakdown: widget.breakdown,
                pending: pending,
                // With the device part alone the note above says what is missing.
                serverError: widget.breakdownError,
                showServerNotice: !deviceOnly,
                onRetry: widget.onRetry,
              ),
            if (tab == 0 && empty) ...[
              const SizedBox(height: Space.s24),
              Entrance(
                index: 1,
                child: FincyCard(
                  child: SizedBox(
                    height: Sizes.emptyCardHeight,
                    child: EmptyState(
                      icon: Icons.call_split_rounded,
                      title: l10n.splitsEmptyTitle,
                      message: l10n.splitsEmptyMessage,
                      actionLabel: l10n.splitsEmptyAction,
                      onAction: () =>
                          showSplitDrawer(context, const SplitNewArgs()),
                    ),
                  ),
                ),
              ),
            ],
            if (tab == 0 && groups != null && balances != null) ...[
              // The header's action is a 48 dp target, taller than the title: the
              // gaps around it are smaller so the titles keep the 24/12 rhythm.
              const SizedBox(height: Space.s12),
              // The control above already says Groups: no second heading.
              // With no groups the button below is the one way in.
              if (groups.isNotEmpty)
                Entrance(
                  index: 1,
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(
                      key: const ValueKey('groups-new-action'),
                      onPressed: () => context.push(Routes.groupNew),
                      child: Text(l10n.splitsNewGroup),
                    ),
                  ),
                ),
              if (groups.isEmpty) ...[
                Entrance(
                  index: 2,
                  child: Text(
                    l10n.splitsGroupsEmpty,
                    style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                      color: context.fincyColors.text2,
                    ),
                  ),
                ),
                const SizedBox(height: Space.s12),
                Entrance(
                  index: 2,
                  child: FincyButton(
                    key: const ValueKey('groups-empty-new'),
                    label: l10n.splitsNewGroup,
                    icon: Icons.group_add_outlined,
                    kind: FincyButtonKind.outline,
                    onPressed: () => context.push(Routes.groupNew),
                  ),
                ),
              ] else ...[
                Entrance(
                  index: 2,
                  child: FincyCard(
                    child: Column(
                      children: separated([
                        for (final g in groups)
                          OrbRow(
                            leading: GroupAvatar(
                              groupId: g.id,
                              photoFileId: g.photoFileId,
                              size: SplitsTokens.rowOrb,
                            ),
                            title: g.name,
                            subtitle: l10n.splitsMembersCount(g.memberCount),
                            trailing: widget.breakdown == null
                                ? null
                                : _groupBalance(widget.breakdown!, g.id),
                            onTap: () => context.push(Routes.groupOf(g.id)),
                          ),
                      ]),
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// What you get back (positive) or owe (negative) in one group: the sum of
/// every person's part in it.
int groupNet(List<BalanceBreakdown> breakdown, String groupId) => breakdown
    .expand((b) => b.parts)
    .where((p) => p.groupId == groupId)
    .fold(0, (sum, p) => sum + p.netPaise);

/// Your balance in a group, at the end of its row.
class _GroupBalance extends StatelessWidget {
  const _GroupBalance({required this.net, required this.cancelsOut});

  final int net;

  /// Something is owed, for a [net] of zero.
  final bool cancelsOut;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final amount = formatRupees(Paise(net.abs()), paise: net % 100 != 0);
    final (label, color) = net > 0
        ? (l10n.splitsYouGetBack(amount), colors.accent)
        : net < 0
        ? (l10n.splitsGroupYouOwe(amount), colors.text)
        : (
            cancelsOut ? l10n.splitsBalancesCancelOut : l10n.splitsGroupSettled,
            colors.text3,
          );
    return Text(
      label,
      textAlign: TextAlign.end,
      style: text.bodyMedium!.copyWith(color: color),
    );
  }
}

/// The hero: the net with you, big; owed to you and you owe, small; and the
/// month's lent line. Dashes until loaded (#95).
class _Summary extends StatelessWidget {
  const _Summary({
    required this.open,
    required this.owed,
    required this.owe,
    required this.lent,
  });

  final bool open;

  /// Null until the month's totals load: a dash, not a zero.
  final int? owed;
  final int owe;

  /// Null until the month's totals load: a dash, not a zero.
  final int? lent;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final owed = this.owed;
    final lent = this.lent;
    final net = owed == null ? null : owed - owe;
    Widget small(String label, Widget amount) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: text.bodyMedium!.copyWith(color: colors.text2)),
          const SizedBox(height: Space.s4),
          amount,
        ],
      ),
    );
    Widget money(int paise, AmountSign sign) => AmountText(
      Paise(paise),
      paise: paise % 100 != 0,
      sign: sign,
      alignment: AlignmentDirectional.centerStart,
    );
    return FincyCard(
      child: Padding(
        padding: const EdgeInsets.all(Space.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.splitsNetWithYou,
              style: text.bodyMedium!.copyWith(color: colors.text2),
            ),
            const SizedBox(height: Space.s4),
            if (net == null)
              Text('–', style: text.headlineMedium)
            else if (net == 0)
              Text(
                open || owe != 0 || owed != 0
                    ? l10n.splitsBalancesCancelOut
                    : l10n.splitsSettledUp,
                style: text.headlineMedium,
              )
            else
              AmountText(
                Paise(net),
                paise: net % 100 != 0,
                sign: net > 0 ? AmountSign.income : AmountSign.none,
                size: AmountSize.large,
                alignment: AlignmentDirectional.centerStart,
              ),
            const SizedBox(height: Space.s16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                small(
                  l10n.splitsOwedToYou,
                  owed == null
                      ? Text('–', style: text.titleMedium)
                      : money(
                          owed,
                          owed == 0 ? AmountSign.none : AmountSign.income,
                        ),
                ),
                small(
                  l10n.splitsYouOwe,
                  owed == null
                      ? Text('–', style: text.titleMedium)
                      : money(
                          owe,
                          owe == 0 ? AmountSign.none : AmountSign.spend,
                        ),
                ),
              ],
            ),
            const SizedBox(height: Space.s12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.splitsLentThisMonth,
                    style: text.bodyMedium!.copyWith(color: colors.text2),
                  ),
                ),
                if (lent == null)
                  Text('–', style: text.bodyMedium)
                else
                  AmountText(
                    Paise(lent),
                    paise: lent % 100 != 0,
                    size: AmountSize.small,
                    alignment: AlignmentDirectional.centerEnd,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
