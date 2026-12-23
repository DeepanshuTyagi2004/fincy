import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/categories.dart';
import '../../app/mask_amounts.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/dot_digits.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../shell/fincy_snack.dart';
import '../transaction/category_sheet.dart';
import '../transaction/pattern_label.dart';
import 'habit_card.dart';

/// A group's heading: small label, with an optional count badge at the end.
class PatternGroupLabel extends StatelessWidget {
  const PatternGroupLabel({super.key, required this.label, this.count});

  final String label;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s12),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                label,
                style: text.titleSmall!.copyWith(color: colors.text2),
              ),
            ),
          ),
          // A dot, not a number (as on the Insights tile); a screen reader
          // still hears the count.
          if (count != null)
            Semantics(
              label: AppLocalizations.of(context).insightsHabitsBadge(count!),
              excludeSemantics: true,
              child: DecoratedBox(
                key: const ValueKey('pattern-count'),
                decoration: BoxDecoration(
                  color: colors.accent,
                  shape: BoxShape.circle,
                ),
                child: const SizedBox.square(dimension: Sizes.badgeDot),
              ),
            ),
        ],
      ),
    );
  }
}

/// [cards] one under the other with a gap, each its own card.
class PatternCardStack extends StatelessWidget {
  const PatternCardStack({super.key, required this.cards});

  final List<Widget> cards;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < cards.length; i++) ...[
        if (i > 0) const SizedBox(height: Space.s12),
        cards[i],
      ],
    ],
  );
}

/// Makes a whole pattern or habit card open the payments behind it (#130): a
/// tap anywhere on [child] pushes [route]. Buttons inside [child] keep their
/// own taps. Read it with [PaymentsLabel], which names the card for a screen
/// reader.
class OpensPayments extends StatelessWidget {
  const OpensPayments({super.key, required this.route, required this.child});

  /// Null when there are no payments to open: the card is not a button.
  final String? route;
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: InkWell(
      onTap: switch (route) {
        final route? => () => context.push(route),
        null => null,
      },
      excludeFromSemantics: true,
      child: child,
    ),
  );
}

/// A screen reader's "Show payments for [name]" button over [child] (the
/// card's text, not its own buttons).
class PaymentsLabel extends StatelessWidget {
  const PaymentsLabel({
    super.key,
    required this.name,
    required this.route,
    required this.child,
    this.label,
  });

  final String name;

  /// Spoken instead of "Show payments for [name]".
  final String? label;

  /// Null when there are no payments to open: [child] reads as it is.
  final String? route;
  final Widget child;

  @override
  Widget build(BuildContext context) => switch (route) {
    final route? => Semantics(
      button: true,
      label: label ?? AppLocalizations.of(context).habitShowPayments(name),
      excludeSemantics: true,
      onTap: () => context.push(route),
      child: child,
    ),
    null => child,
  };
}

/// The card behind every pattern (#109): the theme's lit card gradient, a
/// hairline border and rounded corners, with an optional soft accent glow in
/// the top-right corner. The glow is clipped by the card.
class PatternSurface extends StatelessWidget {
  const PatternSurface({
    super.key,
    required this.child,
    this.radius = Radii.card,
    this.glow = false,
  });

  final Widget child;
  final double radius;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final shape = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colors.litCard.top, colors.litCard.bottom],
        ),
        border: Border.all(color: colors.line),
      ),
      child: ClipRRect(
        borderRadius: shape,
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            if (glow)
              Positioned(
                top: PatternTokens.glowOffset,
                right: PatternTokens.glowOffset,
                width: PatternTokens.glowSize,
                height: PatternTokens.glowSize,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        colors: [
                          colors.accent.withValues(
                            alpha: PatternTokens.glowAlpha,
                          ),
                          colors.accent.withValues(alpha: 0),
                        ],
                        stops: const [0, PatternTokens.glowStop],
                      ),
                    ),
                  ),
                ),
              ),
            child,
          ],
        ),
      ),
    );
  }
}

/// Runs a pattern answer once at a time; a failure shows the usual snack.
mixin _Answering<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  // True while an answer is being saved, so a double tap cannot send a second
  // one (the engine rejects it).
  bool busy = false;

  Future<void> run(Future<void> Function(FincyEngine engine) answer) async {
    if (busy) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final engine = ref.read(engineProvider);
    setState(() => busy = true);
    try {
      await answer(engine);
    } on Object {
      showFincySnack(messenger, l10n.txnSaveFailed);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
}

/// A suggested pattern as a dark card with a corner glow (#109, design B3): a
/// lit category tile with a grey tag and the name, three readouts (count,
/// typical amount, window), then the weekdays as dots on the left and a small
/// Not this circle and Yes pill on the right. At large text the readouts wrap
/// and the buttons drop below the dots. Insights and Your habits both show it.
class PatternAskCard extends ConsumerStatefulWidget {
  const PatternAskCard({super.key, required this.candidate});

  final PatternCandidate candidate;

  @override
  ConsumerState<PatternAskCard> createState() => _PatternAskCardState();
}

class _PatternAskCardState extends ConsumerState<PatternAskCard>
    with _Answering {
  Future<void> _yes() => run((engine) async {
    final c = widget.candidate;
    // A pattern with no suggested category asks for one first.
    final category = c.category ?? await showCategoryPicker(context);
    if (category == null) return;
    await engine.confirmPattern(c.id, category: category);
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final c = widget.candidate;
    final category = c.category;
    final name = category == null ? null : categoryLabel(l10n, category);
    final tag = name == null
        ? l10n.patternTagKind(patternKindLabel(l10n, c.kind))
        : l10n.patternTagGoesTo(name);
    final readouts = patternReadouts(l10n, c);
    final title = patternTitle(l10n, c);
    final route = Routes.transactionsFiltered(ids: c.txnIds, title: title);
    return PatternSurface(
      radius: PatternTokens.radius,
      glow: true,
      child: OpensPayments(
        route: route,
        child: Padding(
          padding: const EdgeInsets.all(Space.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PaymentsLabel(
                name: title,
                route: route,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        PatternIconTile(
                          icon: category == null
                              ? Icons.auto_awesome_outlined
                              : categoryIcon(category),
                        ),
                        const SizedBox(width: Space.s12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tag.toUpperCase(),
                                style: patternTagStyle(context),
                              ),
                              Text(
                                title,
                                style: text.titleMedium!.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (readouts.isNotEmpty) ...[
                      const SizedBox(height: Space.s12),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border(top: BorderSide(color: colors.line)),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.only(top: Space.s12),
                          child: _Readouts(readouts),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: Space.s12),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: Space.s8,
                runSpacing: Space.s8,
                children: [
                  _WeekDots(c.rule?.weekdays ?? const {}),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PatternTapTarget(
                        key: const ValueKey('pattern-not-this'),
                        label: l10n.patternNotThis,
                        onTap: busy
                            ? null
                            : () => run((e) => e.dismissPattern(c.id)),
                        child: const _NotThisCircle(),
                      ),
                      Flexible(
                        child: PatternTapTarget(
                          key: const ValueKey('pattern-yes'),
                          label: name == null
                              ? l10n.patternPickCategory
                              : l10n.patternYesCategory(name),
                          onTap: busy ? null : _yes,
                          child: _YesPill(
                            label: name == null
                                ? l10n.patternPickCategory
                                : l10n.patternYes,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

TextStyle patternTagStyle(BuildContext context) =>
    FincyType.sized(
      Theme.of(context).textTheme.labelSmall!,
      PatternTokens.tagSize,
    ).copyWith(
      letterSpacing: PatternTokens.tagSpacing,
      color: context.fincyColors.text3,
    );

/// The 40 dp lit category tile: faint accent fill, accent border and icon.
class PatternIconTile extends StatelessWidget {
  const PatternIconTile({super.key, required this.icon, this.color});

  final IconData icon;

  /// The tint; the accent when null.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final accent = color ?? context.fincyColors.accent;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: accent.withValues(alpha: PatternTokens.tileFill),
        border: Border.all(
          color: accent.withValues(alpha: PatternTokens.tileBorder),
        ),
        borderRadius: BorderRadius.circular(Radii.small),
      ),
      child: SizedBox.square(
        dimension: PatternTokens.iconTile,
        child: ExcludeSemantics(
          child: Icon(icon, size: PatternTokens.iconSize, color: accent),
        ),
      ),
    );
  }
}

/// Count, Typical (or Amount) and Window: tiny capital labels over 15 sp
/// values. Three equal columns, or a wrapping flow at large text.
class _Readouts extends StatelessWidget {
  const _Readouts(this.items);

  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    final cells = [
      for (final (label, value) in items) _Readout(label: label, value: value),
    ];
    if (stackButtons(context)) {
      return Wrap(spacing: Space.s24, runSpacing: Space.s8, children: cells);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [for (final cell in cells) Expanded(child: cell)],
    );
  }
}

class _Readout extends StatelessWidget {
  const _Readout({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label.toUpperCase(), style: patternTagStyle(context)),
      Text(
        value,
        style:
            FincyType.sized(
              Theme.of(context).textTheme.bodyLarge!,
              PatternTokens.valueSize,
            ).copyWith(
              fontWeight: FontWeight.w600,
              color: context.fincyColors.text,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
      ),
    ],
  );
}

/// Seven small dots, Monday first, with the day letters under them; the
/// pattern's days are lit in the accent.
class _WeekDots extends StatelessWidget {
  const _WeekDots(this.days);

  final Set<int> days;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final letters = AppLocalizations.of(context).patternWeekdayInitials;
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < DateTime.daysPerWeek; i++) ...[
            if (i > 0) const SizedBox(width: PatternTokens.dayGap),
            Column(
              children: [
                DecoratedBox(
                  key: ValueKey('pattern-day-${i + 1}'),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: days.contains(i + 1) ? colors.accent : colors.dmOff,
                  ),
                  child: const SizedBox.square(dimension: PatternTokens.dayDot),
                ),
                const SizedBox(height: Space.s4),
                Text(
                  letters[i],
                  style: patternTagStyle(context).copyWith(
                    letterSpacing: 0,
                    color: days.contains(i + 1) ? colors.text2 : colors.text3,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// A button with a 48 dp touch target around a smaller [child] (the circle
/// and the pill are 32 dp tall). A null [onTap] disables it.
class PatternTapTarget extends StatelessWidget {
  const PatternTapTarget({
    super.key,
    required this.label,
    required this.onTap,
    required this.child,
  });

  final String label;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: InkWell(
      onTap: onTap,
      customBorder: const StadiumBorder(),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: Space.minTarget,
          minHeight: Space.minTarget,
        ),
        // widthFactor: the Yes pill takes its own width, not the whole row.
        child: Center(widthFactor: 1, child: child),
      ),
    ),
  );
}

/// The outlined round ✕.
class _NotThisCircle extends StatelessWidget {
  const _NotThisCircle();

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: colors.line),
      ),
      child: SizedBox.square(
        dimension: PatternTokens.buttonSize,
        child: Icon(
          Icons.close,
          size: PatternTokens.closeIconSize,
          color: colors.text3,
        ),
      ),
    );
  }
}

/// The outlined accent pill: a check mark and "Yes" or "Pick category".
class _YesPill extends StatelessWidget {
  const _YesPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final accent = context.fincyColors.accent;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: accent.withValues(alpha: PatternTokens.yesFill),
        border: Border.all(
          color: accent.withValues(alpha: PatternTokens.yesBorder),
        ),
        borderRadius: BorderRadius.circular(Radii.pill),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: PatternTokens.buttonSize),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.s12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.check,
                size: PatternTokens.closeIconSize,
                color: accent,
              ),
              const SizedBox(width: Space.s4),
              Flexible(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelLarge!.copyWith(
                    fontWeight: FontWeight.w600,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A confirmed or turned-off pattern as a compact card with a switch. Turning
/// a confirmed one off (the switch or the card) asks first; a turned-off one
/// shows a dimmed switch and cannot be turned back on here.
class PatternAutoRow extends ConsumerStatefulWidget {
  const PatternAutoRow({super.key, required this.candidate});

  final PatternCandidate candidate;

  @override
  ConsumerState<PatternAutoRow> createState() => _PatternAutoRowState();
}

class _PatternAutoRowState extends ConsumerState<PatternAutoRow>
    with _Answering {
  Future<void> _offer() async {
    final l10n = AppLocalizations.of(context);
    final c = widget.candidate;
    final turnOff = await showFincyBottomSheet<bool>(
      context,
      title: patternTitle(l10n, c),
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            patternFacts(l10n, c),
            style: Theme.of(
              sheet,
            ).textTheme.bodyMedium!.copyWith(color: sheet.fincyColors.text2),
          ),
          const SizedBox(height: Space.s24),
          FincyButton(
            key: const ValueKey('pattern-turn-off'),
            label: l10n.patternTurnOff,
            kind: FincyButtonKind.secondary,
            onPressed: () => Navigator.of(sheet).pop(true),
          ),
        ],
      ),
    );
    if (turnOff != true || !mounted) return;
    await run((e) => e.turnOffPattern(c.id));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final c = widget.candidate;
    final on = c.status == PatternStatus.confirmed;
    final category = c.category;
    final title = patternTitle(l10n, c);
    // An empty id list would open every transaction.
    final route = c.txnIds.isEmpty
        ? null
        : Routes.transactionsFiltered(ids: c.txnIds, title: title);
    final body = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.s16,
        vertical: Space.s12,
      ),
      child: Row(
        children: [
          Expanded(
            child: PaymentsLabel(
              name: title,
              route: route,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: text.titleMedium),
                  Text(
                    patternFacts(l10n, c),
                    style: text.bodySmall!.copyWith(color: colors.text2),
                  ),
                  if (!on)
                    Padding(
                      padding: const EdgeInsets.only(top: Space.s8),
                      child: _Pill(
                        label: l10n.patternStatusOff,
                        background: colors.surface3,
                        foreground: colors.text2,
                      ),
                    )
                  else if (category != null)
                    Padding(
                      padding: const EdgeInsets.only(top: Space.s8),
                      child: _Pill(
                        label: categoryLabel(l10n, category),
                        foreground: colors.accent,
                        outline: colors.accent,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: Space.s12),
          Semantics(
            label: title,
            child: Switch(
              value: on,
              onChanged: on && !busy ? (_) => _offer() : null,
            ),
          ),
        ],
      ),
    );
    return PatternSurface(
      radius: PatternTokens.autoRadius,
      child: OpensPayments(
        route: route,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Space.minTarget),
          child: body,
        ),
      ),
    );
  }
}

/// A habit: a big dot-digit number and what it counts, on a pattern card.
class HabitTile extends StatelessWidget {
  /// A tile of a [HabitCard]: a rupee figure hides while amounts are hidden.
  HabitTile.card(HabitCard card, {super.key, required BuildContext context})
    : figure = card.figure,
      facts = card.facts(
        AppLocalizations.of(context),
        Localizations.localeOf(context).toString(),
      ),
      isAmount = card.isAmount,
      name = card.name?.call(
        AppLocalizations.of(context),
        Localizations.localeOf(context).toString(),
      ),
      route = card.route(AppLocalizations.of(context));

  final String figure;
  final String facts;
  final bool isAmount;

  /// What a screen reader calls the card; null to read the figure and facts.
  final String? name;

  /// The payments the card opens (#130).
  final String route;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final masked = isAmount && AmountMask.of(context);
    return PatternSurface(
      child: OpensPayments(
        route: route,
        child: PaymentsLabel(
          name: name ?? facts,
          label: name != null
              ? null
              : masked
              ? facts
              : '$figure $facts',
          route: route,
          child: Padding(
            padding: const EdgeInsets.all(Space.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: Sizes.habitDigitsMax,
                    ),
                    child: masked
                        ? Text(maskedAmount, style: text.titleLarge)
                        : DotDigits(figure, on: colors.accent),
                  ),
                ),
                const SizedBox(height: Space.s12),
                Text(
                  facts,
                  style: text.bodyMedium!.copyWith(color: colors.text2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Habit tiles two to a row; one to a row at large text, where a tile would
/// be too narrow for its sentence. The same grid on Insights, View all and
/// Your habits (#120).
class HabitGrid extends StatelessWidget {
  const HabitGrid(this.habits, {super.key});

  final List<HabitCard> habits;

  @override
  Widget build(BuildContext context) {
    final columns = stackButtons(context) ? 1 : 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < habits.length; i += columns) ...[
          if (i > 0) const SizedBox(height: Space.s12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var j = i; j < i + columns; j++) ...[
                  if (j > i) const SizedBox(width: Space.s12),
                  Expanded(
                    child: j < habits.length
                        ? HabitTile.card(
                            habits[j],
                            key: ValueKey(habits[j].key),
                            context: context,
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.foreground,
    this.background,
    this.outline,
  });

  final String label;
  final Color foreground;
  final Color? background;
  final Color? outline;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: background,
      border: outline == null ? null : Border.all(color: outline!),
      borderRadius: BorderRadius.circular(Radii.pill),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.s12,
        vertical: Space.s4,
      ),
      child: Text(
        label,
        style: Theme.of(
          context,
        ).textTheme.labelSmall!.copyWith(color: foreground),
      ),
    ),
  );
}
