import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/categories.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import '../shell/fincy_snack.dart';
import '../transaction/category_sheet.dart';
import '../transaction/pattern_label.dart';

/// "Your patterns" on Insights: the habits Fincy noticed on this phone, one
/// card each in plain words. A new one asks Yes or Not this; a confirmed one
/// says it is auto-categorising and can be turned off; an insight-only one
/// shows its facts. Free for everyone (#66).
class PatternsSection extends ConsumerWidget {
  const PatternsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final patterns = ref.watch(patternsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: l10n.patternsTitle),
        const SizedBox(height: Space.s16),
        patterns.when(
          loading: () => SizedBox(
            height: Sizes.emptyCardHeight,
            child: LoadingState(message: l10n.patternsLoading),
          ),
          error: (_, _) => FincyCard(
            child: ErrorState(
              title: l10n.patternsErrorTitle,
              message: l10n.patternsErrorMessage,
              actionLabel: l10n.homeErrorRetry,
              onAction: () => ref.invalidate(patternsProvider),
            ),
          ),
          data: (list) {
            if (list.isEmpty) {
              return FincyCard(
                child: SizedBox(
                  height: Sizes.emptyCardHeight,
                  child: EmptyState(
                    icon: Icons.auto_awesome_outlined,
                    title: l10n.patternsEmptyTitle,
                    message: l10n.patternsEmptyMessage,
                  ),
                ),
              );
            }
            // Questions first, then what is applied, then the plain facts.
            final sorted = [...list]
              ..sort((a, b) => a.status.index.compareTo(b.status.index));
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final c in sorted) ...[
                  _PatternCard(key: ValueKey('pattern-${c.id}'), candidate: c),
                  if (c != sorted.last) const SizedBox(height: Space.s12),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _PatternCard extends ConsumerStatefulWidget {
  const _PatternCard({super.key, required this.candidate});

  final PatternCandidate candidate;

  @override
  ConsumerState<_PatternCard> createState() => _PatternCardState();
}

class _PatternCardState extends ConsumerState<_PatternCard> {
  // True while an answer is being saved, so a double tap cannot send a second
  // one (the engine rejects it).
  bool _busy = false;

  /// Runs [answer]; a failure shows the usual snack and never crashes.
  Future<void> _run(Future<void> Function(FincyEngine engine) answer) async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final engine = ref.read(engineProvider);
    setState(() => _busy = true);
    try {
      await answer(engine);
    } on Object {
      showFincySnack(messenger, l10n.txnSaveFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _yes() => _run((engine) async {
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
    final insight = c.status == PatternStatus.insight;
    final category = c.category;
    final status = switch (c.status) {
      PatternStatus.suggested => l10n.patternStatusSuggested,
      PatternStatus.confirmed => l10n.patternStatusConfirmed,
      PatternStatus.off => l10n.patternStatusOff,
      _ => null,
    };
    final yes = FincyButton(
      key: const ValueKey('pattern-yes'),
      label: l10n.patternYes,
      onPressed: _busy ? null : _yes,
    );
    final no = FincyButton(
      key: const ValueKey('pattern-not-this'),
      label: l10n.patternNotThis,
      kind: FincyButtonKind.secondary,
      onPressed: _busy ? null : () => _run((e) => e.dismissPattern(c.id)),
    );
    final off = FincyButton(
      key: const ValueKey('pattern-turn-off'),
      label: l10n.patternTurnOff,
      kind: FincyButtonKind.secondary,
      onPressed: _busy ? null : () => _run((e) => e.turnOffPattern(c.id)),
    );
    return FincyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // A habit's facts already name it ("Food delivery: ...").
          if (!insight) ...[
            Text(patternTitle(l10n, c), style: text.titleMedium),
            const SizedBox(height: Space.s4),
          ],
          Text(
            patternFacts(l10n, c),
            style: insight
                ? text.bodyLarge
                : text.bodyMedium!.copyWith(color: colors.text2),
          ),
          if (status != null) ...[
            const SizedBox(height: Space.s12),
            Text(
              status,
              style: text.labelLarge!.copyWith(
                color: c.status == PatternStatus.confirmed
                    ? colors.accent
                    : colors.text2,
              ),
            ),
          ],
          if (category != null && !insight) ...[
            const SizedBox(height: Space.s4),
            Text(
              l10n.patternGoesTo(categoryLabel(l10n, category)),
              style: text.bodySmall!.copyWith(color: colors.text3),
            ),
          ],
          if (c.status == PatternStatus.suggested) ...[
            const SizedBox(height: Space.s16),
            if (stackButtons(context)) ...[
              yes,
              const SizedBox(height: Space.s8),
              no,
            ] else
              Row(
                children: [
                  Expanded(child: yes),
                  const SizedBox(width: Space.s12),
                  Expanded(child: no),
                ],
              ),
          ],
          if (c.status == PatternStatus.confirmed) ...[
            const SizedBox(height: Space.s16),
            off,
          ],
        ],
      ),
    );
  }
}
