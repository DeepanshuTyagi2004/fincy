import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/api/api_exception.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_card.dart';
import 'group_avatar.dart';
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
    if (invites.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s16),
      child: FincyCard(
        key: const ValueKey('invites-card'),
        child: Column(
          children: [
            ...separated([
              for (final i in invites)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: LitTokens.padX,
                    vertical: Space.s12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          ExcludeSemantics(
                            child: i.groupId == null
                                ? PersonOrb(
                                    id: i.inviter.userId,
                                    hue: i.inviter.orbHue,
                                    size: SplitsTokens.rowOrb,
                                  )
                                : GroupAvatar(
                                    groupId: i.groupId!,
                                    photoFileId: i.groupPhotoFileId,
                                    size: SplitsTokens.rowOrb,
                                  ),
                          ),
                          const SizedBox(width: Space.s12),
                          Expanded(
                            child: Text(
                              i.groupName == null
                                  ? l10n.invitesWantsToSplit(i.inviter.name)
                                  : l10n.invitesAddedYou(
                                      i.inviter.name,
                                      i.groupName!,
                                    ),
                              style: text.bodyLarge,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: _busy.contains(i.id)
                                ? null
                                : () => _answer(i, accept: false),
                            child: Text(l10n.invitesReject),
                          ),
                          TextButton(
                            onPressed: _busy.contains(i.id)
                                ? null
                                : () => _answer(i, accept: true),
                            child: Text(l10n.invitesAccept),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
            ]),
            if (_failed)
              Padding(
                padding: FincyCard.inset,
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    _full ? l10n.invitesGroupFull : l10n.invitesFailed,
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium!.copyWith(color: colors.error),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
