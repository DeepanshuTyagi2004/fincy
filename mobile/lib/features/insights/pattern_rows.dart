import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/insights_tokens.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/app_tile.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/list_row.dart';
import '../shell/fincy_snack.dart';
import '../transaction/category_sheet.dart';
import '../transaction/pattern_label.dart';
import 'habit_card.dart';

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

/// A suggested pattern: what Fincy saw, with a yes and a no right under it.
/// A tap opens its sheet, with all its payments (#130).
class PatternAskCard extends ConsumerStatefulWidget {
  const PatternAskCard({super.key, required this.candidate});

  final PatternCandidate candidate;

  @override
  ConsumerState<PatternAskCard> createState() => _PatternAskCardState();
}

enum _Answer { yes, change, no, payments }

class _PatternAskCardState extends ConsumerState<PatternAskCard>
    with _Answering {
  /// Confirms under [category], asking for one when there is none.
  Future<void> _confirm(String? category) => run((engine) async {
    final picked = category ?? await showCategoryPicker(context);
    if (picked == null) return;
    await engine.confirmPattern(widget.candidate.id, category: picked);
  });

  Future<void> _yes() => _confirm(widget.candidate.category);

  Future<void> _no() =>
      run((engine) => engine.dismissPattern(widget.candidate.id));

  Future<void> _open() async {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final c = widget.candidate;
    final title = patternTitle(l10n, c);
    final category = c.category;
    final name = category == null ? null : categoryLabel(l10n, category);
    final days = [...?c.rule?.weekdays]..sort();
    final answer = await showFincyBottomSheet<_Answer>(
      context,
      title: title,
      builder: (sheet) {
        void pop(_Answer a) => Navigator.of(sheet).pop(a);
        Widget fact(String label, String value) => ListRow(
          title: label,
          trailing: Text(
            value,
            style: FincyType.body.copyWith(color: sheet.fincyColors.text),
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              name == null ? patternFacts(l10n, c) : l10n.patternIfYes(name),
              style: FincyType.p.copyWith(color: sheet.fincyColors.soft),
            ),
            const SizedBox(height: Space.s12),
            for (final (label, value) in patternReadouts(l10n, c))
              fact(label, value),
            if (days.isNotEmpty)
              fact(
                l10n.patternReadDays,
                days.map((d) => weekdayName(d, locale)).join(', '),
              ),
            ListRow(
              key: const ValueKey('pattern-see-all'),
              title: l10n.patternSeeAll(c.txnIds.length),
              chevron: true,
              onTap: () => pop(_Answer.payments),
            ),
            const SizedBox(height: Space.s12),
            FincyButton(
              key: const ValueKey('pattern-sheet-yes'),
              label: name == null
                  ? l10n.patternPickCategory
                  : l10n.patternYesCategory(name),
              onPressed: () => pop(_Answer.yes),
            ),
            const SizedBox(height: Space.s8),
            if (name != null) ...[
              FincyButton(
                key: const ValueKey('pattern-sheet-change'),
                label: l10n.patternChangeCategory,
                kind: FincyButtonKind.secondary,
                onPressed: () => pop(_Answer.change),
              ),
              const SizedBox(height: Space.s8),
            ],
            FincyButton(
              key: const ValueKey('pattern-sheet-no'),
              label: l10n.patternNotThis,
              kind: FincyButtonKind.text,
              onPressed: () => pop(_Answer.no),
            ),
          ],
        );
      },
    );
    if (answer == null || !mounted) return;
    switch (answer) {
      case _Answer.yes:
        await _yes();
      case _Answer.change:
        await _confirm(null);
      case _Answer.no:
        await _no();
      case _Answer.payments:
        await context.push(
          Routes.transactionsFiltered(ids: c.txnIds, title: title),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final c = widget.candidate;
    final category = c.category;
    final name = category == null ? null : categoryLabel(l10n, category);
    final yes = FincyButton(
      key: const ValueKey('pattern-yes'),
      label: name == null
          ? l10n.patternPickCategory
          : l10n.patternYesCategory(name),
      kind: FincyButtonKind.secondary,
      onPressed: busy ? null : _yes,
    );
    Widget no({required bool expand}) => FincyButton(
      key: const ValueKey('pattern-not-this'),
      label: l10n.patternNotThis,
      kind: FincyButtonKind.secondary,
      expand: expand,
      onPressed: busy ? null : _no,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.line)),
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: Space.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListRow(
              leading: category == null
                  ? const FincyAppTile.icon(Icons.auto_awesome_outlined)
                  : FincyAppTile.icon(
                      categoryIcon(category),
                      category: category,
                    ),
              title: patternTitle(l10n, c),
              titleMaxLines: InsightsTokens.titleLines,
              footer: Text(
                patternFacts(l10n, c),
                style: FincyType.s.copyWith(color: colors.soft),
              ),
              chevron: true,
              onTap: _open,
            ),
            if (stackButtons(context)) ...[
              yes,
              const SizedBox(height: Space.s8),
              no(expand: true),
            ] else
              Row(
                children: [
                  Expanded(child: yes),
                  const SizedBox(width: Space.s8),
                  no(expand: false),
                ],
              ),
          ],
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
    final c = widget.candidate;
    final on = c.status == PatternStatus.confirmed;
    final category = c.category;
    final title = patternTitle(l10n, c);
    return ListRow(
      leading: category == null
          ? const FincyAppTile.icon(Icons.auto_awesome_outlined)
          : FincyAppTile.icon(categoryIcon(category), category: category),
      title: title,
      titleMaxLines: InsightsTokens.titleLines,
      footer: Text(
        [
          if (!on)
            l10n.patternStatusOff
          else if (category != null)
            categoryLabel(l10n, category),
          patternFacts(l10n, c),
        ].join(' · '),
        style: FincyType.s.copyWith(color: colors.soft),
      ),
      semanticsLabel: l10n.habitShowPayments(title),
      keepChildSemantics: true,
      trailing: Semantics(
        label: title,
        child: Switch(
          value: on,
          onChanged: on && !busy ? (_) => _offer() : null,
        ),
      ),
      onTap: () => context.push(
        Routes.transactionsFiltered(ids: c.txnIds, title: title),
      ),
    );
  }
}

/// A habit: what Fincy worked out, with its figure. It opens the payments
/// behind it (#130); a rupee figure hides while amounts are hidden. The same
/// row on "Your patterns" and "Your habits" (#120).
class HabitRow extends StatelessWidget {
  const HabitRow(this.card, {super.key});

  final HabitCard card;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final figure = !card.isAmount
        ? card.figure
        : AmountMask.of(context)
        ? maskedAmount
        : '₹${card.figure}';
    return ListRow(
      title: card.facts(l10n, locale),
      titleMaxLines: InsightsTokens.titleLines,
      trailing: Text(
        figure,
        style: FincyType.amount.copyWith(color: context.fincyColors.text),
      ),
      chevron: true,
      onTap: () => context.push(card.route(l10n)),
    );
  }
}
