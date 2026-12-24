import 'package:flutter/material.dart';

import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/thread_meter.dart';
import 'breakdown.dart';
import 'compare_periods.dart';

/// A slice's name: its category, or "Other" for the gathered smaller ones.
String sliceLabel(AppLocalizations l10n, Slice slice) =>
    slice.isOther ? l10n.categoryOther : categoryLabel(l10n, slice.key);

/// "Where it went": one row per category with its change on the same days of
/// last month, its amount and a thread in its colour, sized against the
/// largest.
class CategoryRows extends StatelessWidget {
  const CategoryRows({
    super.key,
    required this.slices,
    required this.lastMonth,
    required this.onOpen,
  });

  /// Largest first, as [breakdown] gives them.
  final List<Slice> slices;

  /// Last month's short name (`Nov`).
  final String lastMonth;
  final ValueChanged<Slice> onOpen;

  @override
  Widget build(BuildContext context) {
    final top = slices.fold(
      0,
      (m, s) => s.amount.value > m ? s.amount.value : m,
    );
    return Column(
      children: [
        for (final slice in slices)
          _CategoryRow(
            key: ValueKey('slice-row-${slice.isOther ? 'other' : slice.key}'),
            slice: slice,
            share: top == 0 ? 0 : slice.amount.value / top,
            lastMonth: lastMonth,
            onTap: () => onOpen(slice),
          ),
      ],
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    super.key,
    required this.slice,
    required this.share,
    required this.lastMonth,
    required this.onTap,
  });

  final Slice slice;
  final double share;
  final String lastMonth;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final percent = percentChange(slice.amount, slice.previous);
    final change = switch (percent) {
      null => l10n.compareNew,
      0 => l10n.insightsSameAs(lastMonth),
      final p => l10n.insightsChangeOn(signedPercent(p), lastMonth),
    };
    final name = sliceLabel(l10n, slice);
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.s12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Wraps at large text instead of squeezing the name.
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: Space.s12,
                runSpacing: Space.s4,
                children: [
                  Text(
                    name,
                    style: FincyType.body.copyWith(
                      color: colors.text,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(change, style: FincyType.s.copyWith(color: colors.soft)),
                  Text(
                    formatRupees(slice.amount, paise: false),
                    style: FincyType.amount.copyWith(color: colors.text),
                  ),
                ],
              ),
              const SizedBox(height: Space.s8),
              ThreadMeter(
                value: share,
                color: slice.isOther
                    ? colors.soft
                    : colors.category(slice.key).dye,
                label: name,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
