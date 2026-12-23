import 'dart:math' as math;

import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/subcategories.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/home_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import 'breakdown.dart';
import 'pie_pack.dart';

/// The month's total over one dot pie per slice: a cluster of circles sized
/// by share, each with a two-row dot ring lit clockwise to its share. Tapping
/// a pie lights it teal and the row under the chart shows its amount and its
/// change on last month. Spent and received share it: [spent] only decides
/// how a slice is named and drawn.
class CategoryBreakdown extends StatefulWidget {
  const CategoryBreakdown({
    super.key,
    required this.title,
    required this.slices,
    required this.spent,
    required this.month,
    required this.lastMonth,
    required this.lastMonthShort,
    this.onSeePayments,
    this.onSeeSubcategory,
  });

  final String title;
  final List<Slice> slices;
  final bool spent;

  /// This month's name (`December`), and last month's in full (`November`,
  /// spoken) and short (`Nov`, shown).
  final String month;
  final String lastMonth;
  final String lastMonthShort;

  /// Opens the payments a slice sums; null when the pies have none to open.
  final ValueChanged<Slice>? onSeePayments;

  /// Opens the payments of one row of [Slice.subcategories]; its key is '' for
  /// the payments with none.
  final void Function(Slice slice, String sub)? onSeeSubcategory;

  @override
  State<CategoryBreakdown> createState() => _CategoryBreakdownState();
}

class _CategoryBreakdownState extends State<CategoryBreakdown> {
  int _selected = 0;

  /// The last layout and what it was packed for: packing runs only when the
  /// slices or the width change, not on every tap.
  List<double>? _packedShares;
  PieLayout? _layout;

  String _label(AppLocalizations l10n, Slice s) {
    if (s.isOther) return l10n.categoryOther;
    return widget.spent ? categoryLabel(l10n, s.key) : s.key;
  }

  IconData _icon(Slice s) {
    if (s.isOther) return Icons.more_horiz_rounded;
    return widget.spent
        ? categoryIcon(s.key)
        : Icons.account_balance_wallet_outlined;
  }

  PieLayout _pack(List<double> shares, double width) {
    final last = _layout;
    if (last != null &&
        last.size.width == width &&
        listEquals(_packedShares, shares)) {
      return last;
    }
    _packedShares = shares;
    return _layout = packPies(shares, width);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final slices = widget.slices;
    final selected = math.min(_selected, slices.length - 1);
    final total = slices.fold(const Paise(0), (a, s) => a + s.amount);
    // "Other" gathers several, so count what the slices hold, not the pies.
    final held = slices.fold(
      0,
      (n, s) => n + (widget.spent ? s.categories : s.payers).length,
    );
    // A month can total ₹0 (every payment split with no share of the user's).
    final shares = [
      for (final s in slices)
        total.value == 0 ? 0.0 : s.amount.value / total.value,
    ];
    // A slice of a fraction of a percent still reads as 1%, never 0%; only a
    // ₹0 slice reads 0%, and stays so its payments can be opened.
    int percent(int i) =>
        shares[i] == 0 ? 0 : math.max(1, (shares[i] * 100).round());

    return FincyCard(
      padding: const EdgeInsets.all(Space.s16),
      child: LayoutBuilder(
        builder: (context, box) {
          final layout = _pack(shares, box.maxWidth);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The title has the full width, so it never wraps; the count
              // sits at the end of the total's line.
              Text(
                widget.title,
                style: text.bodySmall!.copyWith(color: colors.text2),
              ),
              const SizedBox(height: Space.s4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Text(
                      formatRupees(total),
                      style: text.headlineMedium,
                    ),
                  ),
                  const SizedBox(width: Space.s12),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: box.maxWidth * Sizes.rowTrailingShare,
                    ),
                    child: Text(
                      widget.spent
                          ? l10n.insightsSliceCount(held)
                          : l10n.insightsPayerCount(held),
                      key: const ValueKey('pie-count'),
                      textAlign: TextAlign.end,
                      style: text.bodySmall!.copyWith(color: colors.text2),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Space.s8),
              Semantics(
                container: true,
                label: widget.spent
                    ? l10n.insightsPiesSpent
                    : l10n.insightsPiesReceived,
                child: SizedBox(
                  width: layout.size.width,
                  height: layout.size.height,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: _Rings(
                          layout: layout,
                          shares: shares,
                          selected: selected,
                        ),
                      ),
                      for (var i = 0; i < slices.length; i++)
                        Positioned(
                          left:
                              layout.pies[i].centre.dx - layout.pies[i].radius,
                          top: layout.pies[i].centre.dy - layout.pies[i].radius,
                          width: layout.pies[i].radius * 2,
                          height: layout.pies[i].radius * 2,
                          child: _PieButton(
                            key: ValueKey('pie-$i'),
                            radius: layout.pies[i].radius,
                            scale: layout.scale,
                            icon: _icon(slices[i]),
                            label: _label(l10n, slices[i]),
                            percent: percent(i),
                            amount: slices[i].amount,
                            selected: i == selected,
                            onTap: () => setState(() => _selected = i),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Space.s8),
              _Detail(
                key: const ValueKey('pie-detail'),
                icon: _icon(slices[selected]),
                label: _label(l10n, slices[selected]),
                share: l10n.insightsShareOfMonth(
                  percent(selected),
                  widget.month,
                ),
                slice: slices[selected],
                lastMonth: widget.lastMonth,
                lastMonthShort: widget.lastMonthShort,
              ),
              for (final sub in slices[selected].subcategories)
                _SubRow(
                  key: ValueKey('slice-sub-${sub.key ?? 'none'}'),
                  label: sub.key == null
                      ? l10n.subcategoryNotSet
                      : subcategoryLabel(l10n, slices[selected].key, sub.key!),
                  amount: sub.amount,
                  onTap: widget.onSeeSubcategory == null
                      ? null
                      : () => widget.onSeeSubcategory!(
                          slices[selected],
                          sub.key ?? '',
                        ),
                ),
              if (widget.onSeePayments != null)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: FincyButton(
                    key: const ValueKey('pie-see-payments'),
                    label: l10n.insightsSeePayments,
                    kind: FincyButtonKind.text,
                    expand: false,
                    onPressed: () => widget.onSeePayments!(slices[selected]),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// The dot rings of every pie, lit in ink, the selected one in teal. They
/// sweep in clockwise once, or stand still when motion is reduced.
class _Rings extends StatelessWidget {
  const _Rings({
    required this.layout,
    required this.shares,
    required this.selected,
  });

  final PieLayout layout;
  final List<double> shares;
  final int selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduced ? 1 : 0, end: 1),
      duration: FincyDurations.l,
      curve: FincyCurves.standard,
      builder: (context, sweep, _) => CustomPaint(
        key: const ValueKey('pie-rings'),
        painter: _RingsPainter(
          layout: layout,
          shares: shares,
          selected: selected,
          sweep: sweep,
          off: colors.dmOff,
          lit: colors.text,
          accent: colors.accent,
        ),
      ),
    );
  }
}

class _RingsPainter extends CustomPainter {
  const _RingsPainter({
    required this.layout,
    required this.shares,
    required this.selected,
    required this.sweep,
    required this.off,
    required this.lit,
    required this.accent,
  });

  final PieLayout layout;
  final List<double> shares;
  final int selected;

  /// How far round the lit dots have come, 0 to 1.
  final double sweep;
  final Color off;
  final Color lit;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (var i = 0; i < layout.pies.length; i++) {
      for (final row in pieRings(layout.pies[i], shares[i], layout.scale)) {
        final shown = (row.lit * sweep).round();
        for (var k = 0; k < row.dots.length; k++) {
          paint.color = k >= shown
              ? off
              : i == selected
              ? accent
              : lit;
          canvas.drawCircle(
            row.dots[k],
            InsightsTokens.pieDot * layout.scale,
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_RingsPainter old) =>
      old.layout != layout ||
      !listEquals(old.shares, shares) ||
      old.selected != selected ||
      old.sweep != sweep ||
      old.off != off ||
      old.lit != lit ||
      old.accent != accent;
}

/// One pie: a glass circle with its name and share, plus its icon and amount
/// when it is big enough. The selected one is teal.
class _PieButton extends StatelessWidget {
  const _PieButton({
    super.key,
    required this.radius,
    required this.scale,
    required this.icon,
    required this.label,
    required this.percent,
    required this.amount,
    required this.selected,
    required this.onTap,
  });

  final double radius;

  /// The cluster's scale (see [PieLayout]).
  final double scale;
  final IconData icon;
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
    final full = radius >= InsightsTokens.pieFullRadius * scale;
    final room = radius * 2 - InsightsTokens.pieLabelInset * scale;
    final nameStyle = text.labelSmall!.copyWith(color: colors.text2);
    final shareStyle = text.titleMedium!.copyWith(
      fontWeight: FontWeight.w700,
      color: selected ? colors.accent : colors.text,
    );
    final amountStyle = text.labelSmall!.copyWith(color: colors.text3);
    // Names wrap between words, never inside one: the labels get at least
    // the widest word's width, and the whole stack scales down to the room.
    final scaler = MediaQuery.textScalerOf(context);
    final width = [
      room,
      for (final word in label.split(' ')) _width(word, nameStyle, scaler),
      _width('$percent%', shareStyle, scaler),
      if (full) _width(money, amountStyle, scaler),
    ].reduce(math.max);
    return Semantics(
      button: true,
      selected: selected,
      label: l10n.insightsSliceLabel(label, percent, money),
      excludeSemantics: true,
      child: AnimatedScale(
        scale: selected ? InsightsTokens.pieSelectedScale : 1,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : FincyDurations.s,
        curve: FincyCurves.standard,
        child: Material(
          type: MaterialType.transparency,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: ShapeDecoration(
              color: selected ? colors.accentSoft : colors.surface,
              shape: CircleBorder(
                side: BorderSide(
                  color: selected ? colors.accentSoft : colors.glassLine,
                ),
              ),
            ),
            child: InkWell(
              onTap: onTap,
              customBorder: const CircleBorder(),
              child: Center(
                // Long names wrap to two lines; anything still too big for
                // the circle (large text) scales down rather than spill.
                child: SizedBox.square(
                  dimension: room,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: width,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (full) ...[
                            SizedBox.square(
                              dimension: InsightsTokens.pieIcon,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: colors.surface2,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  icon,
                                  size: InsightsTokens.pieIconGlyph,
                                  color: colors.text,
                                ),
                              ),
                            ),
                            const SizedBox(height: InsightsTokens.pieIconGap),
                          ],
                          Text(
                            label,
                            textAlign: TextAlign.center,
                            maxLines: InsightsTokens.pieLabelLines,
                            overflow: TextOverflow.ellipsis,
                            style: nameStyle,
                          ),
                          Text('$percent%', style: shareStyle),
                          if (full) Text(money, style: amountStyle),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The laid-out width of [word] in [style].
double _width(String word, TextStyle style, TextScaler scaler) {
  final painter = TextPainter(
    text: TextSpan(text: word, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// The selected slice under the chart: icon, name, share of the month,
/// amount and change on last month. Read out when it changes.
class _Detail extends StatelessWidget {
  const _Detail({
    super.key,
    required this.icon,
    required this.label,
    required this.share,
    required this.slice,
    required this.lastMonth,
    required this.lastMonthShort,
  });

  final IconData icon;
  final String label;
  final String share;
  final Slice slice;
  final String lastMonth;
  final String lastMonthShort;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface2,
          borderRadius: BorderRadius.circular(InsightsTokens.detailRadius),
          border: Border.all(color: colors.line),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s12,
            vertical: InsightsTokens.detailPadV,
          ),
          child: LayoutBuilder(
            builder: (context, box) => Row(
              children: [
                SizedBox.square(
                  dimension: InsightsTokens.detailIcon,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.bg,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      icon,
                      size: InsightsTokens.detailGlyph,
                      color: colors.text,
                    ),
                  ),
                ),
                const SizedBox(width: Space.s8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodyMedium!.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      // Wraps rather than cut the month short on a
                      // narrow phone.
                      Text(
                        share,
                        style: text.labelSmall!.copyWith(color: colors.text3),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Space.s8),
                // Ends flush right; scales down rather than push the name out
                // at large text.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: box.maxWidth * Sizes.rowTrailingShare,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          formatRupees(slice.amount),
                          style: text.titleMedium!.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: Space.s4),
                        _Change(
                          slice: slice,
                          lastMonth: lastMonth,
                          lastMonthShort: lastMonthShort,
                        ),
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

/// One subcategory of the selected slice; a tap opens its payments.
class _SubRow extends StatelessWidget {
  const _SubRow({
    super.key,
    required this.label,
    required this.amount,
    required this.onTap,
  });

  final String label;
  final Paise amount;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Semantics(
        button: onTap != null,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(InsightsTokens.detailRadius),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Space.minTarget),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.s12,
                vertical: Space.s8,
              ),
              // At large text the amount moves under a long name.
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: Space.s12,
                children: [
                  Text(
                    label,
                    style: text.bodyMedium!.copyWith(color: colors.text2),
                  ),
                  Text(formatRupees(amount), style: text.titleSmall),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The slice against last month: an arrow and the change in percent, or a
/// note that last month had none.
class _Change extends StatelessWidget {
  const _Change({
    required this.slice,
    required this.lastMonth,
    required this.lastMonthShort,
  });

  final Slice slice;
  final String lastMonth;
  final String lastMonthShort;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final before = slice.previous.value;
    final now = slice.amount.value;
    final String shown;
    final String spoken;
    IconData? arrow;
    if (before == 0) {
      shown = spoken = l10n.insightsChangeNone(lastMonthShort);
    } else {
      final change = ((now - before).abs() * 100 / before).round();
      shown = l10n.insightsChange(change, lastMonthShort);
      if (change == 0) {
        arrow = Icons.arrow_forward_rounded;
        spoken = l10n.insightsChangeSame(lastMonth);
      } else if (now > before) {
        arrow = Icons.arrow_upward_rounded;
        spoken = l10n.insightsChangeUp(change, lastMonth);
      } else {
        arrow = Icons.arrow_downward_rounded;
        spoken = l10n.insightsChangeDown(change, lastMonth);
      }
    }
    final style = text.labelSmall!.copyWith(
      fontWeight: FontWeight.w600,
      color: colors.text2,
    );
    return Semantics(
      label: spoken,
      excludeSemantics: true,
      child: DecoratedBox(
        key: const ValueKey('pie-change'),
        decoration: BoxDecoration(
          color: colors.bg,
          borderRadius: BorderRadius.circular(Radii.pill),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s12,
            vertical: InsightsTokens.changePadV,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (arrow != null) ...[
                Icon(
                  arrow,
                  size: InsightsTokens.changeArrow,
                  color: colors.text2,
                ),
                const SizedBox(width: Space.s4),
              ],
              Text(shown, style: style),
            ],
          ),
        ),
      ),
    );
  }
}
