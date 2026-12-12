import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/format.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/rings.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import 'new_split_page.dart';
import 'pending_people.dart';
import 'split_snapshot.dart';
import 'splits_models.dart';
import 'splits_repository.dart';
import 'splits_widgets.dart';

/// One group: the net balance in rings of member orbs, the members with what
/// each owes, and the group's expenses.
class GroupPage extends ConsumerWidget {
  const GroupPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final detail = ref.watch(groupDetailProvider(id));
    final me = ref.watch(meIdProvider);
    // The saved copy learns the members, so the popup has them the first time.
    ref.listen(groupDetailProvider(id), (_, next) {
      if (next.value case final d?) {
        unawaited(
          ref
              .read(splitSnapshotProvider.notifier)
              .rememberGroup(d.id, d.members),
        );
      }
    });

    final Widget body;
    if (detail.hasError || me.hasError) {
      body = ErrorState(
        title: l10n.splitsErrorTitle,
        message: l10n.splitsErrorMessage,
        actionLabel: l10n.splitsErrorRetry,
        onAction: () {
          ref
            ..invalidate(groupDetailProvider(id))
            ..invalidate(meIdProvider);
        },
      );
    } else if (!detail.hasValue || !me.hasValue) {
      body = LoadingState(message: l10n.splitsLoading);
    } else {
      body = _Content(
        group: detail.requireValue,
        me: me.requireValue,
        pending: ref.watch(pendingPeopleProvider).value ?? const PendingState(),
      );
    }

    return FincyScaffold(
      body: Column(
        children: [
          SplitsHeader(title: detail.value?.name ?? l10n.splitsGroups),
          Expanded(child: body),
        ],
      ),
    );
  }
}

class _Content extends StatelessWidget {
  const _Content({
    required this.group,
    required this.me,
    required this.pending,
  });

  final GroupDetail group;
  final String me;
  final PendingState pending;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final net = group.net;
    final others = group.members.where((m) => m.userId != me).toList();
    final caption = net > 0
        ? l10n.splitsGetBack
        : net < 0
        ? l10n.splitsYouOwe
        : l10n.splitsSettledUp;
    String nameOf(String userId) => group.members
        .firstWhere(
          (m) => m.userId == userId,
          orElse: () => Member(userId: userId, name: ''),
        )
        .name;
    // An expense recorded by someone who is neither payer nor on a share.
    String addedBy(Expense e, String paid) {
      final outside =
          e.createdBy != e.payerUserId &&
          e.shares.every((x) => x.userId != e.createdBy);
      final name = nameOf(e.createdBy);
      if (!outside || name.isEmpty) return paid;
      return e.createdBy == me
          ? l10n.splitsPaidAddedByYou(paid)
          : l10n.splitsPaidAddedBy(paid, name);
    }

    int netOf(String userId) => group.balances
        .where((b) => b.userId == userId)
        .fold(0, (a, b) => a + b.netPaise);

    return PinnedBody(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The orb at the top of the rings sticks out above their box.
          const SizedBox(height: Space.s24),
          Center(
            child: Rings(
              size: SplitsTokens.groupRings,
              center: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    caption,
                    style: text.bodyMedium!.copyWith(color: colors.text2),
                  ),
                  if (net != 0)
                    AmountText(
                      Paise(net.abs()),
                      sign: net > 0 ? AmountSign.income : AmountSign.spend,
                      size: AmountSize.large,
                      alignment: Alignment.center,
                    ),
                ],
              ),
              satellites: [
                for (
                  var i = 0;
                  i < others.length && i < SplitsTokens.maxRingOrbs;
                  i++
                )
                  RingSatellite(
                    angle: SplitsTokens.orbAngles[i],
                    child: PersonOrb(
                      id: others[i].userId,
                      hue: others[i].orbHue,
                      size: SplitsTokens.ringOrb,
                    ),
                  ),
              ],
            ),
          ),
          // Clear of the node travelling on the outer ring.
          const SizedBox(height: Space.s8),
          Center(
            child: Text(
              '${group.name} · ${l10n.splitsMembersCount(group.members.length)}',
              style: text.bodyMedium!.copyWith(color: colors.text3),
            ),
          ),
          const SizedBox(height: Space.s24),
          SectionHeader(title: l10n.splitsMembers),
          const SizedBox(height: Space.s12),
          FincyCard(
            child: Column(
              children: separated([
                for (final m in others)
                  OrbRow(
                    leading: PersonOrb(
                      id: m.userId,
                      hue: m.orbHue,
                      size: SplitsTokens.rowOrb,
                    ),
                    title: m.name,
                    subtitle: balanceCaption(l10n, netOf(m.userId)),
                    trailing: netOf(m.userId) == 0
                        ? null
                        : BalanceAmount(netOf(m.userId)),
                    onTap: () => context.push(
                      Routes.personOf(m.userId, groupId: group.id),
                    ),
                  ),
                for (final m in pending.inGroup(group.id))
                  OrbRow(
                    leading: PersonOrb(id: m.id, size: SplitsTokens.rowOrb),
                    title: m.name,
                    subtitle: l10n.splitsNotOnFincy,
                    trailing: BalanceAmount(pending.net(m.id)),
                    onTap: () => context.push(Routes.personOf(m.id)),
                  ),
              ]),
            ),
          ),
          const SizedBox(height: Space.s24),
          SectionHeader(title: l10n.splitsExpenses),
          const SizedBox(height: Space.s12),
          FincyCard(
            child: group.expenses.isEmpty
                ? Padding(
                    padding: FincyCard.inset,
                    child: Text(
                      l10n.splitsNoExpenses,
                      style: text.bodyMedium!.copyWith(color: colors.text3),
                    ),
                  )
                : Column(
                    children: separated([
                      for (final e in group.expenses)
                        OrbRow(
                          leading: FincyCard(
                            radius: Radii.pill,
                            child: SizedBox.square(
                              dimension: SplitsTokens.rowOrb,
                              child: Icon(
                                Icons.receipt_long_outlined,
                                size: Sizes.tileIcon,
                                color: colors.text,
                              ),
                            ),
                          ),
                          title: e.note ?? l10n.splitsExpenseFallback,
                          subtitle: addedBy(
                            e,
                            e.payerUserId == me
                                ? l10n.splitsYouPaid(formatIstDate(e.createdAt))
                                : l10n.splitsPaidBy(
                                    nameOf(e.payerUserId),
                                    formatIstDate(e.createdAt),
                                  ),
                          ),
                          trailing: AmountText(Paise(e.paise)),
                        ),
                    ]),
                  ),
          ),
        ],
      ),
      actions: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          FincyButton(
            label: l10n.splitsGroupSplit,
            onPressed: () => context.push(
              Routes.splitNew,
              extra: SplitNewArgs(groupId: group.id),
            ),
          ),
          const SizedBox(height: Space.s12),
          FincyButton(
            label: l10n.splitsInviteWithCode,
            icon: Icons.group_add_outlined,
            kind: FincyButtonKind.secondary,
            onPressed: () => context.push(Routes.groupInviteOf(group.id)),
          ),
        ],
      ),
    );
  }
}
