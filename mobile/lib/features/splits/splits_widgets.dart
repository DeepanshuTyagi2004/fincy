import 'dart:math' as math;

import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/api/api_exception.dart';
import '../../app/format.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/orb_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/orb.dart';

/// The server refused a split, settlement or group because the person shares
/// no group with the user (403 `not_connected`).
bool isNotConnected(Object e) =>
    e is ApiException && e.status == 403 && e.code == 'not_connected';

/// The message for [isNotConnected], with a way on: a group of one's own,
/// from which others are invited with a code.
class NotConnectedNotice extends StatelessWidget {
  const NotConnectedNotice({super.key, this.onInvite});

  /// Where the action goes; null opens the New group screen.
  final VoidCallback? onInvite;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            l10n.splitsNotConnected,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium!.copyWith(color: context.fincyColors.error),
          ),
        ),
        const SizedBox(height: Space.s8),
        FincyButton(
          key: const ValueKey('not-connected-invite'),
          label: l10n.splitsNotConnectedAction,
          kind: FincyButtonKind.secondary,
          onPressed: onInvite ?? () => context.push(Routes.groupNew),
        ),
      ],
    );
  }
}

/// Goes back, or to the Splits tab when this screen was opened directly.
void leave(BuildContext context) =>
    context.canPop() ? context.pop() : context.go(Routes.splits);

/// The orb hue the server stores for a user, by name; null falls back to the
/// hue picked from the id.
OrbHue? orbHueOf(String? name) {
  for (final hue in OrbHue.values) {
    if (hue.name == name) return hue;
  }
  return null;
}

/// A person's orb: the same one everywhere, from their id.
class PersonOrb extends StatelessWidget {
  const PersonOrb({super.key, required this.id, this.hue, required this.size});

  final String id;
  final String? hue;
  final double size;

  @override
  Widget build(BuildContext context) =>
      Orb(id: id, size: size, hue: orbHueOf(hue));
}

/// Back button, centred title and a slot balancing the back button; the
/// header of the full screens.
class SplitsHeader extends StatelessWidget {
  const SplitsHeader({super.key, required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.screen,
        vertical: Space.s8,
      ),
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.glass,
              shape: BoxShape.circle,
              border: Border.all(color: colors.glassLine),
            ),
            child: SizedBox.square(
              dimension: Space.minTarget,
              child: IconButton(
                key: const ValueKey('splits-back'),
                tooltip: l10n.splitsBack,
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
                onPressed: () => context.canPop()
                    ? context.pop()
                    : context.go(Routes.splits),
              ),
            ),
          ),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ),
          trailing ?? const SizedBox.square(dimension: Space.minTarget),
        ],
      ),
    );
  }
}

/// What a balance reads as: teal `+` when they owe the user, plain `−` when
/// the user owes, "Settled" at zero.
class BalanceAmount extends StatelessWidget {
  const BalanceAmount(
    this.net, {
    super.key,
    this.size = AmountSize.medium,
    this.alignment = AlignmentDirectional.centerEnd,
  });

  final int net;
  final AmountSize size;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    if (net == 0) {
      return Align(
        alignment: alignment,
        child: Text(
          AppLocalizations.of(context).splitsSettled,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium!.copyWith(color: context.fincyColors.text3),
        ),
      );
    }
    return AmountText(
      Paise(net.abs()),
      sign: net > 0 ? AmountSign.income : AmountSign.spend,
      size: size,
      alignment: alignment,
    );
  }
}

/// The caption under a name for a balance.
String balanceCaption(AppLocalizations l10n, int net) => net > 0
    ? l10n.splitsOwesYou
    : net < 0
    ? l10n.splitsYouOweThem
    : l10n.splitsSettledUp;

/// A list row with a leading widget (an orb), title, subtitle and a trailing
/// amount; the row of every Splits list.
class OrbRow extends StatelessWidget {
  const OrbRow({
    super.key,
    required this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  final Widget leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: Space.minTarget),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.s16,
          vertical: Space.s12,
        ),
        child: LayoutBuilder(
          builder: (context, box) => Row(
            children: [
              ExcludeSemantics(child: leading),
              const SizedBox(width: Space.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.titleMedium),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: text.bodySmall!.copyWith(color: colors.text3),
                      ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: Space.s12),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: box.maxWidth * Sizes.rowTrailingShare,
                  ),
                  child: trailing,
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return Semantics(
      container: true,
      button: onTap != null,
      child: Material(
        type: MaterialType.transparency,
        child: onTap == null ? row : InkWell(onTap: onTap, child: row),
      ),
    );
  }
}

/// Rows separated by hairlines, inside one glass card.
class RowDivider extends StatelessWidget {
  const RowDivider({super.key});

  @override
  Widget build(BuildContext context) => Divider(
    height: 1,
    thickness: 1,
    indent: Space.s16,
    endIndent: Space.s16,
    color: context.fincyColors.line,
  );
}

/// Children with a hairline between each.
List<Widget> separated(List<Widget> rows) => [
  for (var i = 0; i < rows.length; i++) ...[
    if (i > 0) const RowDivider(),
    rows[i],
  ],
];

/// The first word of a name, for titles that must fit beside the back button.
String firstName(String name) => name.trim().split(RegExp(r'\s+')).first;

/// The most of the screen the pinned actions may take.
const double _actionsShare = .5;

/// A full-screen body: [body] scrolls, [actions] stay pinned at the bottom
/// above the gesture bar and the keyboard (inputs and actions at the bottom,
/// the hero on top). Bottom padding keeps the actions off the edge.
class PinnedBody extends StatelessWidget {
  const PinnedBody({
    super.key,
    required this.body,
    required this.actions,
    this.centre = false,
  });

  final Widget body;
  final Widget actions;

  /// Centres a short [body] between the header and the actions instead of
  /// leaving a gap under it.
  final bool centre;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                Space.screen,
                Space.s8,
                Space.screen,
                Space.s16,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: centre
                      ? math.max(0, box.maxHeight - Space.s8 - Space.s16)
                      : 0,
                ),
                child: centre ? Center(child: body) : body,
              ),
            ),
          ),
        ),
        // Capped, so large text on a small phone scrolls the actions
        // instead of overflowing.
        ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * _actionsShare,
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              Space.screen,
              Space.s8,
              Space.screen,
              FincyContentInset.of(context) + Space.s16,
            ),
            child: actions,
          ),
        ),
      ],
    );
  }
}

/// Gate content (countdown, block) centred on the screen, scrolling when it
/// outgrows it (large text, small phones).
Widget centredGate(List<Widget> children) => LayoutBuilder(
  builder: (context, box) => SingleChildScrollView(
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: box.maxHeight),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  ),
);

/// A section title with a text action pinned to the right edge. (The shared
/// `SectionHeader` gives the action half the row, which floats it mid-row.)
class SplitsSectionHeader extends StatelessWidget {
  const SplitsSectionHeader({
    super.key,
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Semantics(
            header: true,
            child: Text(title, style: text.titleLarge),
          ),
        ),
        const SizedBox(width: Space.s12),
        Flexible(
          child: InkWell(
          onTap: onAction,
          borderRadius: BorderRadius.circular(Radii.small),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: Space.minTarget,
              minWidth: Space.minTarget,
            ),
            child: Center(
              widthFactor: 1,
              child: Text(
                actionLabel,
                style: text.bodyMedium!.copyWith(
                  color: context.fincyColors.text2,
                ),
              ),
            ),
          ),
        ),
        ),
      ],
    );
  }
}
