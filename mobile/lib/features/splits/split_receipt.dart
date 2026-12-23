import 'dart:math' as math;

import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';

import '../../app/format.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart' show stackButtons;
import '../../widgets/amount_text.dart';
import '../../widgets/app_tile.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/list_row.dart';
import 'splits_models.dart';

/// The day a split happened, as shown (`5 Dec 2026`).
String splitDay(DateTime d) =>
    formatIstDate(istDayStartUtc(d.year, d.month, d.day));

/// A split as plain text for the share sheet: the title, total, payer and day,
/// then one line per share. It is read by someone else, so [nameOf] must not
/// call the sender "You"; [payer] is the payer as named mid-sentence.
String splitSummary(
  AppLocalizations l10n,
  Expense e,
  String Function(String userId) nameOf, {
  required String payer,
}) {
  String money(int paise) => formatRupees(Paise(paise));
  return [
    l10n.splitsShareHeader(
      e.note ?? l10n.splitsExpenseFallback,
      money(e.paise),
      payer,
      splitDay(e.occurredOn),
    ),
    for (final s in e.shares)
      l10n.splitsShareLine(nameOf(s.userId), money(s.paise)),
  ].join('\n');
}

/// "Paid by you · split equally" for a saved split. [payer] is the payer as
/// named inside "Paid by …". Shares a paisa apart are still equal.
String splitPaidLine(AppLocalizations l10n, Expense e, String payer) {
  final parts = [for (final s in e.shares) s.paise];
  final equal =
      parts.isEmpty || parts.reduce(math.max) - parts.reduce(math.min) <= 1;
  return l10n.splitHowSummary(
    payer,
    equal ? l10n.splitTypeEqually : l10n.splitTypeExact,
  );
}

/// The top of a split: its tile and name, [group] and day, the amount and who
/// paid how.
class SplitHead extends StatelessWidget {
  const SplitHead({
    super.key,
    required this.expense,
    required this.group,
    required this.payer,
  });

  final Expense expense;

  /// The group's name; null outside a group or while it is not read.
  final String? group;
  final String payer;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final soft = text.bodyMedium!.copyWith(color: colors.soft);
    final e = expense;
    final title = e.note ?? l10n.splitsExpenseFallback;
    final day = splitDay(e.occurredOn);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            ExcludeSemantics(child: FincyAppTile.initial(title)),
            const SizedBox(width: Space.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(title, style: text.titleMedium),
                  ),
                  Text(group == null ? day : '$group · $day', style: soft),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.s16),
        AmountText(
          Paise(e.paise),
          size: AmountSize.hero,
          alignment: AlignmentDirectional.centerStart,
        ),
        const SizedBox(height: Space.s8),
        Text(splitPaidLine(l10n, e, payer), style: soft),
      ],
    );
  }
}

/// Each share: the face, what the person has to do about it and the amount.
/// [me] is the signed-in user's id.
class SplitShares extends StatelessWidget {
  const SplitShares({
    super.key,
    required this.expense,
    required this.me,
    required this.nameOf,
    required this.inline,
  });

  final Expense expense;
  final String me;
  final String Function(String userId) nameOf;

  /// [nameOf] for a name inside a sentence.
  final String Function(String userId) inline;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final e = expense;
    return Column(
      children: [
        for (final s in e.shares)
          ListRow(
            leading: FincyAppTile.face(nameOf(s.userId)),
            title: nameOf(s.userId),
            titleMaxLines: null,
            subtitle: s.userId == e.payerUserId
                ? l10n.splitsPaidTheBill
                : e.payerUserId == me
                ? l10n.splitsOwesYou
                : l10n.splitsOwesPerson(inline(e.payerUserId)),
            // At large text the figure takes its own line.
            trailing: stackButtons(context) ? null : AmountText(Paise(s.paise)),
            footer: stackButtons(context) ? AmountText(Paise(s.paise)) : null,
          ),
      ],
    );
  }
}

/// The receipt after a save: the split on one slip, cut off above the shares.
class SplitReceipt extends StatelessWidget {
  const SplitReceipt({
    super.key,
    required this.expense,
    required this.group,
    required this.me,
    required this.nameOf,
    required this.inline,
  });

  final Expense expense;
  final String? group;
  final String me;
  final String Function(String userId) nameOf;
  final String Function(String userId) inline;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return FincyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: FincyCard.inset,
            child: SplitHead(
              expense: expense,
              group: group,
              payer: inline(expense.payerUserId),
            ),
          ),
          SizedBox(
            height: Space.s24,
            child: CustomPaint(
              key: const ValueKey('receipt-perforation'),
              painter: _Perforation(
                notch: colors.surface,
                ring: colors.litCard.ring,
                dash: colors.faint,
              ),
            ),
          ),
          Padding(
            padding: FincyCard.inset,
            child: SplitShares(
              expense: expense,
              me: me,
              nameOf: nameOf,
              inline: inline,
            ),
          ),
        ],
      ),
    );
  }
}

/// A dashed line between two notches cut into the card's sides.
class _Perforation extends CustomPainter {
  const _Perforation({
    required this.notch,
    required this.ring,
    required this.dash,
  });

  final Color notch;
  final Color ring;
  final Color dash;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final r = y;
    final line = Paint()
      ..color = dash
      ..strokeWidth = 1.5;
    const gap = 6.0;
    const mark = 6.0;
    for (
      var x = Space.s24 + r;
      x < size.width - Space.s24 - r;
      x += mark + gap
    ) {
      canvas.drawLine(
        Offset(x, y),
        Offset((x + mark).clamp(0, size.width - Space.s24 - r), y),
        line,
      );
    }
    for (final cx in [0.0, size.width]) {
      canvas.drawCircle(Offset(cx, y), r, Paint()..color = notch);
      canvas.drawCircle(
        Offset(cx, y),
        r,
        Paint()
          ..color = ring
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(_Perforation old) =>
      old.notch != notch || old.ring != ring || old.dash != dash;
}
