import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/api/api_exception.dart';
import '../../app/dealt.dart';
import '../../app/format.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../app/theme/fincy_type.dart';
import '../../widgets/app_tile.dart';
import '../../widgets/asking_card.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/list_row.dart';
import '../../widgets/list_search.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/states.dart';
import 'people_repository.dart';
import 'splits_models.dart';
import 'splits_repository.dart';
import 'splits_widgets.dart';

/// The invites other people sent the user that are still open, or none while
/// they load, fail or there are none.
List<Invite> incomingInvites(AsyncValue<InviteInbox> inbox) => [
  for (final i in inbox.value?.incoming ?? const <Invite>[])
    if (i.status == 'pending') i,
];

/// The incoming invites with Accept and Reject. Accepting joins the group or
/// connects, so groups, balances and the totals are read again.
class InvitesCard extends ConsumerStatefulWidget {
  const InvitesCard({super.key});

  @override
  ConsumerState<InvitesCard> createState() => _InvitesCardState();
}

class _InvitesCardState extends ConsumerState<InvitesCard> {
  /// Invites answered here: hidden at once, before the list is read again.
  final _answered = <String>{};
  final _busy = <String>{};
  bool _failed = false;

  /// The group has no room: trying again cannot help.
  bool _full = false;

  Future<void> _answer(Invite invite, {required bool accept}) async {
    setState(() {
      _busy.add(invite.id);
      _failed = false;
    });
    try {
      final people = ref.read(peopleRepositoryProvider);
      await (accept ? people.accept(invite.id) : people.reject(invite.id));
      if (!mounted) return;
      _answered.add(invite.id);
      ref.invalidate(invitesProvider);
      if (accept) refreshSplits(ref);
    } on Object catch (e) {
      // The row may be gone already: read the list again.
      ref.invalidate(invitesProvider);
      if (mounted) {
        _failed = true;
        _full = e is ApiException && e.code == 'group_full';
      }
    }
    if (mounted) setState(() => _busy.remove(invite.id));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final invites = [
      for (final i in incomingInvites(ref.watch(invitesProvider)))
        if (!_answered.contains(i.id)) i,
    ];
    return Column(
      key: const ValueKey('invites-card'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MorphSize(
          child: ListSearch<Invite>(
            items: invites,
            text: (i) => [
              i.inviter.name,
              formatIstDate(i.createdAt),
              i.groupName == null
                  ? l10n.invitesSplitWithMe
                  : l10n.invitesJoin(i.groupName!),
            ].join(' '),
            builder: (context, shown) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final i in shown) ...[
                  AskingCard(
                    key: ValueKey('invite-${i.id}'),
                    colour: i.groupId == null
                        ? null
                        : ref.groupDealt('group:${i.groupId}').pigment,
                    minHeight: 0,
                    header: Text(
                      l10n.invitesByline(
                        i.inviter.name,
                        formatIstDate(i.createdAt),
                      ),
                      style: FincyType.body,
                    ),
                    title: i.groupName == null
                        ? l10n.invitesSplitWithMe
                        : l10n.invitesJoin(i.groupName!),
                    actions: [
                      AskingButton(
                        label: l10n.invitesAccept,
                        filled: true,
                        onPressed: _busy.contains(i.id)
                            ? null
                            : () => _answer(i, accept: true),
                      ),
                      AskingButton(
                        label: l10n.invitesReject,
                        onPressed: _busy.contains(i.id)
                            ? null
                            : () => _answer(i, accept: false),
                      ),
                    ],
                  ),
                  const SizedBox(height: Space.s12),
                ],
              ],
            ),
          ),
        ),
        Reveal(
          child: !_failed
              ? null
              : Semantics(
                  liveRegion: true,
                  child: Text(
                    _full ? l10n.invitesGroupFull : l10n.invitesFailed,
                    style: text.bodyMedium!.copyWith(color: colors.error),
                  ),
                ),
        ),
        Reveal(
          child: _failed || invites.isNotEmpty
              ? null
              : SizedBox(
                  height: Sizes.emptyCardHeight,
                  child: EmptyState(
                    icon: Icons.mail_outline_rounded,
                    title: l10n.invitesEmptyTitle,
                    message: l10n.invitesEmptyMessage,
                    flush: true,
                  ),
                ),
        ),
      ],
    );
  }
}

/// The line on the Splits tab that leads to the invites; nothing when there
/// are none.
class InvitesRow extends ConsumerWidget {
  const InvitesRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final invites = incomingInvites(ref.watch(invitesProvider));
    return Reveal(
      child: invites.isEmpty
          ? null
          : Padding(
              padding: const EdgeInsets.only(bottom: Space.s16),
              child: ListRow(
                key: const ValueKey('invites-row'),
                leading: FincyAppTile.face(invites.first.inviter.name),
                title: l10n.splitsInvitesWaiting(invites.length),
                titleMaxLines: 2,
                chevron: true,
                onTap: () => context.push(Routes.invites),
              ),
            ),
    );
  }
}

/// The invites on their own screen.
class InvitesPage extends StatelessWidget {
  const InvitesPage({super.key});

  @override
  Widget build(BuildContext context) => FincyScaffold(
    body: Column(
      children: [
        SplitsHeader(title: AppLocalizations.of(context).invitesTitle),
        const Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              Space.screen,
              Space.s8,
              Space.screen,
              Space.s24,
            ),
            child: InvitesCard(),
          ),
        ),
      ],
    ),
  );
}
