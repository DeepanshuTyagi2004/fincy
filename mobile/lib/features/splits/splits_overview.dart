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
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/list_row.dart';
import '../../widgets/swipe_action.dart';
import 'invite_to_fincy_sheet.dart';
import 'pending_people.dart';
import 'remove_pending_person.dart';
import 'splits_models.dart';
import 'splits_widgets.dart';

/// One person on the Overview tab: their net with you and where it comes from.
class _Person {
  const _Person({
    required this.id,
    required this.name,
    required this.hue,
    required this.net,
    required this.lines,
    this.phone,
    this.cancelsOut = false,
  });

  final String id;
  final String name;
  final String? hue;
  final int net;
  final List<String> lines;

  /// Set for someone kept only on this phone (they can be removed).
  final String? phone;

  /// Parts that are owed and add up to nothing.
  final bool cancelsOut;
}

/// The Overview tab: one row per person (Fincy users and phone-only people),
/// largest amount first, each with its breakdown by group and one-to-one.
/// [breakdown] is null while the server part has not loaded or failed (#95:
/// never a stale figure); the phone-only people show regardless.
class SplitsOverview extends StatelessWidget {
  const SplitsOverview({
    super.key,
    required this.breakdown,
    required this.pending,
    required this.serverError,
    required this.showServerNotice,
    required this.onRetry,
  });

  /// False when the page already says the server part is missing.
  final bool showServerNotice;

  final List<BalanceBreakdown>? breakdown;
  final PendingState pending;
  final Object? serverError;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    String signed(int paise) => formatRupees(
      Paise(paise),
      paise: paise % 100 != 0,
      sign: paise > 0 ? AmountSign.income : AmountSign.spend,
    );
    final people = <_Person>[
      for (final b in breakdown ?? const <BalanceBreakdown>[])
        _Person(
          id: b.userId,
          // A deleted account has no name.
          name: b.name.isEmpty ? l10n.splitsSomeone : b.name,
          hue: b.orbHue,
          net: b.netPaise,
          cancelsOut: b.netPaise == 0 && b.parts.any((p) => p.netPaise != 0),
          lines: [
            for (final p in b.parts)
              l10n.splitsPartLine(
                p.groupId == null
                    ? l10n.splitsJustYouTwo
                    : p.groupName ?? l10n.splitsDeletedGroup,
                signed(p.netPaise),
              ),
          ],
        ),
      for (final m in pending.members)
        // Settled phone-only people have no row, like the server's.
        if (pending.net(m.id) != 0)
          _Person(
            id: m.id,
            name: m.name,
            hue: null,
            phone: m.phone,
            net: pending.net(m.id),
            lines: [
              l10n.splitsPartLine(
                l10n.splitsOnlyOnPhone,
                signed(pending.net(m.id)),
              ),
            ],
          ),
    ]..sort((a, b) => b.net.abs().compareTo(a.net.abs()));

    final notice = breakdown != null || !showServerNotice
        ? null
        : serverError == null
        ? Text(
            l10n.splitsLoading,
            style: text.bodyMedium!.copyWith(color: context.fincyColors.text2),
          )
        : ServerPartNotice(error: serverError!, onRetry: onRetry);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (notice != null) ...[
          notice,
          if (people.isNotEmpty) const SizedBox(height: Space.s12),
        ],
        if (people.isNotEmpty)
          FincyCard(
            child: Column(
              children: separated([
                for (final p in people) _OverviewRow(person: p),
              ]),
            ),
          )
        else if (notice == null && showServerNotice)
          Text(
            l10n.splitsOverviewEmpty,
            style: text.bodyMedium!.copyWith(color: context.fincyColors.text2),
          ),
      ],
    );
  }
}

class _OverviewRow extends ConsumerWidget {
  const _OverviewRow({required this.person});

  final _Person person;

  Future<void> _menu(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return showFincyBottomSheet<void>(
      context,
      title: person.name,
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListRow(
            key: const ValueKey('overview-row-invite'),
            icon: Icons.person_add_alt_1_rounded,
            title: l10n.inviteToFincyTitle,
            onTap: () {
              Navigator.of(sheet).pop();
              showInviteToFincy(
                context,
                name: person.name,
                phone: person.phone!,
                id: person.id,
              );
            },
          ),
          ListRow(
            key: const ValueKey('overview-row-remove'),
            icon: Icons.delete_outline_rounded,
            iconColor: context.fincyColors.error,
            title: l10n.splitsRemovePerson(person.name),
            onTap: () {
              Navigator.of(sheet).pop();
              unawaited(_remove(context, ref));
            },
          ),
        ],
      ),
    );
  }

  Future<void> _remove(BuildContext context, WidgetRef ref) =>
      removePendingPerson(context, ref, id: person.id, name: person.name);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final net = person.net;
    final sentence = person.cancelsOut
        ? l10n.splitsCancelOut(person.name)
        : net == 0
        ? l10n.splitsSettledWith(person.name)
        : net < 0
        ? l10n.splitsYouOweAmount(
            person.name,
            formatRupees(Paise(-net), paise: net % 100 != 0),
          )
        : l10n.splitsOwesYouAmount(
            person.name,
            formatRupees(Paise(net), paise: net % 100 != 0),
          );
    final row = Semantics(
      container: true,
      button: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => context.push(Routes.personOf(person.id)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Space.minTarget),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: LitTokens.padX,
                vertical: Space.s12,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExcludeSemantics(
                    child: PersonOrb(
                      id: person.id,
                      hue: person.hue,
                      size: SplitsTokens.rowOrb,
                    ),
                  ),
                  const SizedBox(width: Space.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(sentence, style: text.titleMedium),
                        for (final line in person.lines)
                          Text(
                            line,
                            style: text.bodySmall!.copyWith(
                              color: colors.text3,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (person.phone == null) return row;
    // Someone kept only on this phone: swipe left to remove, or long-press.
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onLongPress: () => unawaited(_menu(context, ref)),
      child: SwipeAction(
        key: ValueKey('overview-swipe-${person.id}'),
        enabled: true,
        onTrigger: () => unawaited(_remove(context, ref)),
        icon: Icons.delete_outline_rounded,
        label: l10n.splitsRemovePerson(person.name),
        color: colors.error,
        child: row,
      ),
    );
  }
}
