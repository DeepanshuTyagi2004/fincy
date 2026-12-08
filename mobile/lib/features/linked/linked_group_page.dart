import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/entrance.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/pill.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import '../transaction/transaction_row.dart';
import 'link_suggestion_card.dart';
import 'linked_providers.dart';

/// One group of linked payments (#105): the person, the net, every payment as
/// its own row (a tap opens that payment), and the answer to give. A
/// suggestion offers Club and Keep separate; a clubbed group offers Unclub.
class LinkedGroupPage extends ConsumerWidget {
  const LinkedGroupPage({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final group = ref.watch(linkedGroupProvider(id));
    return FincyScaffold(
      body: Column(
        children: [
          FincyScreenHeader(title: l10n.linkedGroupTitle),
          Expanded(
            child: group.when(
              loading: () => LoadingState(message: l10n.homeLoading),
              error: (_, _) => ErrorState(
                title: l10n.homeErrorTitle,
                message: l10n.homeErrorMessage,
                actionLabel: l10n.homeErrorRetry,
                onAction: () => ref.invalidate(linkedGroupProvider(id)),
                pinAction: true,
              ),
              data: (g) => g == null
                  ? ErrorState(
                      title: l10n.linkedNotFoundTitle,
                      message: l10n.linkedNotFoundMessage,
                      actionLabel: l10n.notFoundAction,
                      onAction: () => context.go(Routes.home),
                      pinAction: true,
                    )
                  : _Body(group: g, now: ref.watch(nowProvider)),
            ),
          ),
        ],
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.group, required this.now});

  final LinkSuggestion group;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final status = group.members.first.groupStatus;
    final buttons = switch (status) {
      GroupStatus.suggested => [
        FincyButton(
          key: const ValueKey('link-club'),
          label: l10n.linkedClub,
          onPressed: () =>
              answerLink(context, ref, (e) => e.clubGroup(group.id)),
        ),
        FincyButton(
          key: const ValueKey('link-keep'),
          label: l10n.linkedKeepSeparate,
          kind: FincyButtonKind.secondary,
          onPressed: () =>
              answerLink(context, ref, (e) => e.keepSeparate(group.id)),
        ),
      ],
      GroupStatus.clubbed => [
        FincyButton(
          key: const ValueKey('link-unclub'),
          label: l10n.linkedUnclub,
          kind: FincyButtonKind.secondary,
          onPressed: () => answerLink(context, ref, (e) => e.unclub(group.id)),
        ),
      ],
      null => const <Widget>[],
    };
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        Space.screen,
        Space.s16,
        Space.screen,
        FincyContentInset.of(context) + Space.s16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Entrance(
            index: 0,
            child: Column(
              children: [
                Text(
                  group.counterparty,
                  textAlign: TextAlign.center,
                  maxLines: Sizes.payeeMaxLines,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleLarge,
                ),
                const SizedBox(height: Space.s4),
                LinkedNetAmount(
                  net: group.net,
                  direction: group.netDirection,
                  size: AmountSize.hero,
                  alignment: Alignment.center,
                ),
                const SizedBox(height: Space.s12),
                FincyPill(
                  label: l10n.txnTypeLinked(group.members.length),
                  icon: Icons.link_rounded,
                ),
                if (status != null) ...[
                  const SizedBox(height: Space.s8),
                  Text(
                    status == GroupStatus.clubbed
                        ? l10n.linkedClubbedNote
                        : l10n.linkedSuggestedNote,
                    textAlign: TextAlign.center,
                    style: text.bodySmall!.copyWith(color: colors.text2),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: Space.s24),
          SectionHeader(title: l10n.linkedPaymentsHeader),
          FincyCard(
            padding: const EdgeInsets.symmetric(horizontal: Space.s16),
            child: Column(
              children: [
                for (final m in group.members)
                  TransactionRow(
                    key: ValueKey('linked-member-${m.id}'),
                    entry: ownEntry(m),
                    now: now,
                  ),
              ],
            ),
          ),
          for (final b in buttons) ...[const SizedBox(height: Space.s12), b],
        ],
      ),
    );
  }
}
