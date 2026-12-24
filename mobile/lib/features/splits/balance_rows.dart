import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/format.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/list_row.dart';
import '../../widgets/swipe_action.dart';
import 'invite_to_fincy_sheet.dart';
import 'pending_people.dart';
import 'remove_pending_person.dart';
import 'splits_models.dart';
import 'splits_widgets.dart';

/// One person with their net with you and where it comes from. The tab and the
/// overview show the same rows from this.
class OpenPerson {
  const OpenPerson({
    required this.id,
    required this.name,
    required this.net,
    required this.lines,
    required this.reason,
    this.hue,
    this.phone,
    this.cancelsOut = false,
  });

  final String id;
  final String name;
  final String? hue;
  final int net;

  /// `Goa trip · +₹560`, one per part.
  final List<String> lines;

  /// Where it comes from, in a few words: the group names.
  final String reason;

  /// Set for someone kept only on this phone (they can be removed).
  final String? phone;

  /// Parts that are owed and add up to nothing.
  final bool cancelsOut;
}

/// Amounts with a sign: `+₹560`, `−₹120`.
String signedRupees(int paise) => formatRupees(
  Paise(paise),
  sign: paise > 0 ? AmountSign.income : AmountSign.spend,
);

/// Rupees without a sign; paise only when there are some.
String plainRupees(int paise) => formatRupees(Paise(paise.abs()));

/// Everyone with something open, largest first: Fincy users from [breakdown]
/// (null while it has not loaded) and the people kept on this phone.
List<OpenPerson> openPeople(
  AppLocalizations l10n,
  List<BalanceBreakdown>? breakdown,
  PendingState pending,
) {
  final people = <OpenPerson>[];
  for (final b in breakdown ?? const <BalanceBreakdown>[]) {
    String label(BalancePart p) => p.groupId == null
        ? l10n.splitsJustYouTwo
        : p.groupName ?? l10n.splitsDeletedGroup;
    people.add(
      OpenPerson(
        id: b.userId,
        // A deleted account has no name.
        name: b.name.isEmpty ? l10n.splitsSomeone : b.name,
        hue: b.orbHue,
        net: b.netPaise,
        cancelsOut: b.netPaise == 0 && b.parts.any((p) => p.netPaise != 0),
        reason: b.parts.map(label).join(', '),
        lines: [
          for (final p in b.parts)
            l10n.splitsPartLine(label(p), signedRupees(p.netPaise)),
        ],
      ),
    );
  }
  for (final m in pending.members) {
    // Settled phone-only people have no row, like the server's.
    if (pending.net(m.id) == 0) continue;
    people.add(
      OpenPerson(
        id: m.id,
        name: m.name,
        phone: m.phone,
        net: pending.net(m.id),
        reason: l10n.splitsOnlyOnPhone,
        lines: [
          l10n.splitsPartLine(
            l10n.splitsOnlyOnPhone,
            signedRupees(pending.net(m.id)),
          ),
        ],
      ),
    );
  }
  return people..sort((a, b) => b.net.abs().compareTo(a.net.abs()));
}

/// What a search over [person]'s row matches: the name, the amount and where it
/// comes from.
String personSearchText(AppLocalizations l10n, OpenPerson person) => [
  balanceSentence(l10n, person),
  person.name,
  plainRupees(person.net),
  person.reason,
  ...person.lines,
].join(' ');

/// What the balance with [person] reads as, in a sentence.
String balanceSentence(AppLocalizations l10n, OpenPerson person) {
  final net = person.net;
  return person.cancelsOut
      ? l10n.splitsCancelOut(person.name)
      : net == 0
      ? l10n.splitsSettledWith(person.name)
      : net < 0
      ? l10n.splitsYouOweAmount(person.name, plainRupees(net))
      : l10n.splitsOwesYouAmount(person.name, plainRupees(net));
}

/// One open person row: face, name, where it comes from, amount. It opens the
/// person; someone kept only on this phone can be swiped or long-pressed to be
/// removed or invited.
class PersonBalanceRow extends ConsumerWidget {
  const PersonBalanceRow({
    super.key,
    required this.person,
    this.detailed = false,
    this.action,
  });

  final OpenPerson person;

  /// Each part on its own line with its amount, instead of the group names.
  final bool detailed;

  /// A button under the words, such as Settle up.
  final Widget? action;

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
    final direction = net > 0
        ? l10n.splitsOwesYou
        : net < 0
        ? l10n.splitsYouOweThem
        : person.cancelsOut
        ? l10n.splitsBalancesCancelOut
        : l10n.splitsSettledUp;
    final content = OrbRow(
      flush: true,
      leading: PersonOrb(
        id: person.id,
        name: person.name,
        size: SplitsTokens.rowOrb,
      ),
      title: person.name,
      // A word joiner keeps a minus with its amount on a narrow line.
      subtitle: detailed
          ? person.lines.join('\n').replaceAll('−', '−\u2060')
          : person.phone == null
          ? person.reason
          : l10n.splitsOnlyOnPhone,
      trailing: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // No sign: the word under it says which way it goes.
          if (net != 0)
            Text(
              plainRupees(net),
              style: FincyType.amount.copyWith(color: colors.text),
            ),
          Text(
            direction,
            textAlign: TextAlign.end,
            style: text.labelSmall!.copyWith(color: colors.text2),
          ),
        ],
      ),
      onTap: () => context.push(Routes.personOf(person.id)),
    );
    final act = action;
    final row = Semantics(
      container: true,
      // The sentence says who owes whom.
      label: balanceSentence(l10n, person),
      child: act == null
          ? content
          // Beside the row where there is room, else under it.
          : LayoutBuilder(
              builder: (context, box) =>
                  !stackButtons(context) &&
                      box.maxWidth >= SplitsTokens.inlineActionWidth
                  ? Row(
                      children: [
                        Expanded(child: content),
                        const SizedBox(width: Space.s12),
                        act,
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        content,
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: act,
                        ),
                        const SizedBox(height: Space.s8),
                      ],
                    ),
            ),
    );
    if (person.phone == null) return row;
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
