import 'dart:math' as math;

import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';

import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/home_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/glass_panel.dart';
import 'breakdown.dart';

/// The month's total, a ring of its slices and one row per slice (label,
/// share, amount). Tapping a row lights its segment. Spent and received share
/// it: [spent] only decides how a slice is named.
class CategoryBreakdown extends StatefulWidget {
  const CategoryBreakdown({
    super.key,
    required this.title,
    required this.slices,
    required this.spent,
  });

  final String title;
  final List<Slice> slices;
  final bool spent;

  @override
  State<CategoryBreakdown> createState() => _CategoryBreakdownState();
}

class _CategoryBreakdownState extends State<CategoryBreakdown> {
  int _selected = 0;

  String _label(AppLocalizations l10n, Slice s) {
    if (s.isOther) return l10n.categoryOther;
    return widget.spent ? categoryLabel(l10n, s.key) : s.key;
  }

  /// Slice colours: the lit one in the accent, the others fading out.
  Color _colorOf(FincyColors colors, int i) => i == _selected
      ? colors.accent
      : colors.text.withValues(
          alpha: math.max(
            InsightsTokens.sliceAlphaFloor,
            InsightsTokens.sliceAlphaFirst - i * InsightsTokens.sliceAlphaStep,
          ),
        );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final slices = widget.slices;
    final selected = math.min(_selected, slices.length - 1);
    final total = slices.fold(const Paise(0), (a, s) => a + s.amount);
    int percent(Slice s) => (s.amount.value * 100 / total.value).round();

    return GlassPanel(
      padding: const EdgeInsets.all(Space.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The title has the full width, so it never wraps; the count sits
          // at the end of the total's line.
          Text(
            widget.title,
            style: text.bodySmall!.copyWith(color: colors.text2),
          ),
          const SizedBox(height: Space.s4),
          LayoutBuilder(
            builder: (context, box) => Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(formatRupees(total), style: text.headlineMedium),
                ),
                const SizedBox(width: Space.s12),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: box.maxWidth * Sizes.rowTrailingShare,
                  ),
                  child: Text(
                    l10n.insightsSliceCount(slices.length),
                    textAlign: TextAlign.end,
                    style: text.bodySmall!.copyWith(color: colors.text2),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.s16),
          Center(
            child: Semantics(
              label: l10n.insightsRingLabel(
                _label(l10n, slices[selected]),
                percent(slices[selected]),
              ),
              excludeSemantics: true,
              child: SizedBox.square(
                dimension: InsightsTokens.ringSize,
                child: CustomPaint(
                  painter: _RingPainter(
                    fractions: [
                      for (final s in slices) s.amount.value / total.value,
                    ],
                    colors: [
                      for (var i = 0; i < slices.length; i++)
                        _colorOf(colors, i),
                    ],
                    track: colors.line,
                  ),
                  child: Center(
                    child: FractionallySizedBox(
                      widthFactor: InsightsTokens.ringInnerShare,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              _label(l10n, slices[selected]),
                              maxLines: 1,
                              style: text.bodySmall!.copyWith(
                                color: colors.text2,
                              ),
                            ),
                          ),
                          Text(
                            '${percent(slices[selected])}%',
                            style: text.headlineMedium!.copyWith(
                              color: colors.accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: Space.s16),
          for (var i = 0; i < slices.length; i++)
            _SliceRow(
              key: ValueKey('slice-$i'),
              swatch: _colorOf(colors, i),
              label: _label(l10n, slices[i]),
              percent: percent(slices[i]),
              amount: slices[i].amount,
              selected: i == selected,
              onTap: () => setState(() => _selected = i),
            ),
        ],
      ),
    );
  }
}

class _SliceRow extends StatelessWidget {
  const _SliceRow({
    super.key,
    required this.swatch,
    required this.label,
    required this.percent,
    required this.amount,
    required this.selected,
    required this.onTap,
  });

  final Color swatch;
  final String label;
  final int percent;
  final Paise amount;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final money = formatRupees(amount);
    return Semantics(
      button: true,
      selected: selected,
      label: l10n.insightsSliceLabel(label, percent, money),
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Radii.small),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Space.minTarget),
          child: LayoutBuilder(
            builder: (context, box) => Row(
              children: [
                SizedBox.square(
                  dimension: InsightsTokens.swatch,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: swatch,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: Space.s12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    // Same size either way; the lit row is only bolder.
                    style: text.bodyMedium!.copyWith(
                      fontWeight: selected ? FontWeight.w600 : null,
                    ),
                  ),
                ),
                const SizedBox(width: Space.s12),
                // Ends flush right; scales down rather than push the label out
                // at large text.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: box.maxWidth * Sizes.rowTrailingShare,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$percent%',
                          style: text.bodySmall!.copyWith(color: colors.text2),
                        ),
                        const SizedBox(width: Space.s12),
                        Text(money, style: text.titleSmall),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.fractions,
    required this.colors,
    required this.track,
  });

  final List<double> fractions;
  final List<Color> colors;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = InsightsTokens.ringStroke;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawArc(rect, 0, 2 * math.pi, false, paint);
    // A single slice is a full ring: no gap to leave.
    final gap = fractions.length == 1 ? 0.0 : InsightsTokens.ringGap;
    var start = -math.pi / 2;
    for (var i = 0; i < fractions.length; i++) {
      final sweep = fractions[i] * 2 * math.pi;
      paint.color = colors[i];
      canvas.drawArc(
        rect,
        start + gap / 2,
        math.max(0.0, sweep - gap),
        false,
        paint,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fractions != fractions || old.colors != colors || old.track != track;
}
