import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_type.dart';
import '../app/theme/number_tokens.dart';
import '../app/theme/pigments.dart';
import '../app/theme/tokens.dart';
import '../l10n/gen/app_localizations.dart';
import 'silk.dart';

/// One column: its [label] underneath, its [value] (paise, or any count) and
/// the [amount] written over it when chosen.
@immutable
class SilkColumn {
  const SilkColumn({
    required this.label,
    required this.value,
    required this.amount,
    this.pigment,
  });

  final String label;
  final int value;
  final String amount;

  /// Its category; null draws in ink over brass silk.
  final Pigment? pigment;
}

/// Wide tinted columns (`c-bars` option 5). The chosen one turns to moving
/// silk with its amount on top. Tap a column, or drag across them.
///
/// `SilkColumns(columns: months, selected: 5, onSelected: pick,
///   semanticsLabel: l10n.trendsTitle)`
class SilkColumns extends StatelessWidget {
  const SilkColumns({
    super.key,
    required this.columns,
    required this.selected,
    required this.onSelected,
    this.height = ColumnTokens.height,
    this.semanticsLabel,
  });

  final List<SilkColumn> columns;
  final int selected;
  final ValueChanged<int> onSelected;

  /// Height of the bars with the chosen amount above them.
  final double height;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    if (columns.isEmpty) return SizedBox(height: height);
    final l10n = AppLocalizations.of(context);
    var top = 0;
    for (final column in columns) {
      if (column.value > top) top = column.value;
    }
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: semanticsLabel,
      child: LayoutBuilder(
        builder: (context, box) {
          void at(double x) {
            final i = (x * columns.length ~/ box.maxWidth).clamp(
              0,
              columns.length - 1,
            );
            if (i != selected) onSelected(i);
          }

          // Only sideways drags are taken: the page still scrolls.
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => at(d.localPosition.dx),
            onHorizontalDragStart: (d) => at(d.localPosition.dx),
            onHorizontalDragUpdate: (d) => at(d.localPosition.dx),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, column) in columns.indexed) ...[
                  if (i > 0) const SizedBox(width: ColumnTokens.gap),
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: i == selected,
                      label: l10n.chartPoint(column.label, column.amount),
                      excludeSemantics: true,
                      onTap: () => onSelected(i),
                      child: _column(context, i, top),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _column(BuildContext context, int i, int top) {
    final colors = context.fincyColors;
    final column = columns[i];
    final on = i == selected;
    final pigment = column.pigment;
    final dye = pigment?.tones(colors.brightness, colors.page).dye;
    final share = top <= 0 ? 0.0 : (column.value / top).clamp(0.0, 1.0);
    final amountStyle = FincyType.s.copyWith(
      color: colors.text,
      fontWeight: FontWeight.w600,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final amountRoom =
        MediaQuery.textScalerOf(context).scale(amountStyle.fontSize!) *
        amountStyle.height!;
    final room = height - amountRoom - Space.s8;
    final bar = (share * room).clamp(ColumnTokens.minBar, room);
    // The outer columns' amounts lean inwards, so they stay on screen.
    final lean = i == 0
        ? AlignmentDirectional.bottomStart
        : i == columns.length - 1
        ? AlignmentDirectional.bottomEnd
        : AlignmentDirectional.bottomCenter;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: height,
          width: double.infinity,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (on) ...[
                SizedBox(
                  height: amountRoom,
                  child: OverflowBox(
                    alignment: lean.resolve(Directionality.of(context)),
                    maxWidth: double.infinity,
                    child: Text(column.amount, style: amountStyle),
                  ),
                ),
                const SizedBox(height: Space.s8),
              ],
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(ColumnTokens.topRadius),
                  bottom: Radius.circular(ColumnTokens.footRadius),
                ),
                child: SizedBox(
                  key: ValueKey('silk-column-$i'),
                  height: bar,
                  child: on
                      ? Silk(pigment: pigment ?? Pigments.plain, cover: true)
                      : ColoredBox(
                          color: Color.lerp(
                            colors.page,
                            dye ?? colors.text,
                            ColumnTokens.paleShare,
                          )!,
                        ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: Space.s8),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            column.label,
            maxLines: 1,
            style: FincyType.s.copyWith(
              color: on ? colors.text : colors.soft,
              fontWeight: on ? FontWeight.w600 : null,
            ),
          ),
        ),
      ],
    );
  }
}
