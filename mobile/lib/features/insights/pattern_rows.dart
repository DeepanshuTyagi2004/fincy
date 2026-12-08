import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/categories.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/dot_digits.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import '../shell/fincy_snack.dart';
import '../transaction/category_sheet.dart';
import '../transaction/pattern_label.dart';

/// Inner padding of a row in a pattern list: 20 on the left, 16 elsewhere
/// (design A, #96).
const _rowPadding = EdgeInsets.fromLTRB(
  LitTokens.padX,
  Space.s16,
  Space.s16,
  Space.s16,
);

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
          if (count != null)
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.accent,
                borderRadius: BorderRadius.circular(Radii.pill),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.s8,
                  vertical: Space.s4,
                ),
                child: Text(
                  '$count',
                  key: const ValueKey('pattern-count'),
                  style: text.labelSmall!.copyWith(
                    color: colors.onAccent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One FincyCard holding [rows] with a hairline between them.
class PatternListCard extends StatelessWidget {
  const PatternListCard({super.key, required this.rows});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return FincyCard(
      // The rows' ink stays inside the card's rounded corners.
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.card),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0)
                Divider(height: 1, thickness: 1, color: colors.litCard.ring),
              rows[i],
            ],
          ],
        ),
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

/// A suggested pattern as its own lit card: a lit category tile, the name,
/// the facts as small chips, where its payments go, and a full-width Yes /
/// Not this row (stacked at large text). Insights and Your habits both show it.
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
    final yes = FincyButton(
      key: const ValueKey('pattern-yes'),
      label: name == null ? l10n.patternYes : l10n.patternYesCategory(name),
      onPressed: busy ? null : _yes,
    );
    final no = FincyButton(
      key: const ValueKey('pattern-not-this'),
      label: l10n.patternNotThis,
      kind: FincyButtonKind.secondary,
      onPressed: busy ? null : () => run((e) => e.dismissPattern(c.id)),
    );
    return FincyCard(
      padding: FincyCard.inset,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              FincyCard(
                selected: true,
                radius: Radii.tile,
                child: SizedBox.square(
                  dimension: Sizes.tile,
                  child: ExcludeSemantics(
                    child: Icon(
                      category == null
                          ? Icons.auto_awesome_outlined
                          : categoryIcon(category),
                      size: Sizes.tileIcon,
                      color: colors.accent,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: Space.s12),
              Expanded(
                child: Text(patternTitle(l10n, c), style: text.titleMedium),
              ),
            ],
          ),
          const SizedBox(height: Space.s12),
          Wrap(
            spacing: Space.s8,
            runSpacing: Space.s8,
            children: [
              for (final chip in patternChips(l10n, c))
                _Pill(
                  label: chip,
                  background: colors.surface2,
                  foreground: colors.text2,
                ),
            ],
          ),
          if (name != null) ...[
            const SizedBox(height: Space.s12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: _Pill(
                label: l10n.patternGoesTo(name),
                foreground: colors.accent,
                outline: colors.accent,
              ),
            ),
          ],
          const SizedBox(height: Space.s16),
          if (stackButtons(context)) ...[
            yes,
            const SizedBox(height: Space.s8),
            no,
          ] else
            // Stretched, so one wrapping label does not make the buttons
            // different heights.
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: yes),
                  const SizedBox(width: Space.s8),
                  Expanded(child: no),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A confirmed or turned-off pattern as a compact row with a switch. Turning
/// a confirmed one off (the switch or the row) asks first; a turned-off one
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
    final body = Padding(
      padding: _rowPadding,
      child: Row(
        children: [
          Expanded(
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
    if (!on) return body;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: busy ? null : _offer,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Space.minTarget),
          child: body,
        ),
      ),
    );
  }
}

/// A habit: a big dot-digit number and what it counts, in a lit tile.
class HabitTile extends StatelessWidget {
  const HabitTile({super.key, required this.candidate});

  final PatternCandidate candidate;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return FincyCard(
      padding: FincyCard.inset,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: Sizes.habitDigitsMax),
              child: DotDigits(patternFigure(candidate), on: colors.accent),
            ),
          ),
          const SizedBox(height: Space.s12),
          Text(
            patternFacts(AppLocalizations.of(context), candidate),
            style: Theme.of(
              context,
            ).textTheme.bodyMedium!.copyWith(color: colors.text2),
          ),
        ],
      ),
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
