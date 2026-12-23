import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';

import '../../app/format.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_card.dart';
import 'splits_models.dart';
import 'splits_widgets.dart' show PersonOrb;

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
  String? payer,
}) {
  String money(int paise) =>
      formatRupees(Paise(paise), paise: paise % 100 != 0);
  return [
    l10n.splitsShareHeader(
      e.note ?? l10n.splitsExpenseFallback,
      money(e.paise),
      payer ?? nameOf(e.payerUserId),
      splitDay(e.occurredOn),
    ),
    for (final s in e.shares)
      l10n.splitsShareLine(nameOf(s.userId), money(s.paise)),
  ].join('\n');
}

/// A split as a till receipt: title, day and amount on top, a perforated
/// divider with a notch at each side, who paid, each share on a dotted leader
/// and the total.
class SplitReceipt extends StatelessWidget {
  const SplitReceipt({
    super.key,
    required this.expense,
    required this.nameOf,
    required this.payer,
  });

  final Expense expense;
  final String Function(String userId) nameOf;

  /// The payer as named inside "Paid by …".
  final String payer;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final e = expense;
    return FincyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.s24,
              Space.s24,
              Space.s24,
              Space.s16,
            ),
            child: Column(
              children: [
                Text(
                  e.note ?? l10n.splitsExpenseFallback,
                  style: text.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: Space.s4),
                Text(
                  splitDay(e.occurredOn),
                  style: text.bodyMedium!.copyWith(color: colors.text2),
                ),
                const SizedBox(height: Space.s12),
                AmountText(
                  Paise(e.paise),
                  size: AmountSize.large,
                  paise: e.paise % 100 != 0,
                  alignment: Alignment.center,
                ),
              ],
            ),
          ),
          SizedBox(
            height: Space.s24,
            child: CustomPaint(
              key: const ValueKey('receipt-perforation'),
              painter: _Perforation(
                notch: colors.surface,
                ring: colors.litCard.ring,
                dash: colors.text3,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.s24,
              Space.s8,
              Space.s24,
              Space.s24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    PersonOrb(id: e.payerUserId, size: Space.s24),
                    const SizedBox(width: Space.s8),
                    Expanded(
                      child: Text(
                        l10n.splitsDetailPaidBy(payer),
                        style: text.bodyMedium!.copyWith(color: colors.text2),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Space.s12),
                for (final s in e.shares)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: Space.s4),
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            nameOf(s.userId),
                            style: text.bodyLarge,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: Space.s8,
                            ),
                            child: CustomPaint(
                              painter: _Dots(colors.text3),
                              child: const SizedBox(height: 1),
                            ),
                          ),
                        ),
                        AmountText(Paise(s.paise), paise: s.paise % 100 != 0),
                      ],
                    ),
                  ),
                const SizedBox(height: Space.s8),
                Divider(height: 1, color: colors.surface3),
                const SizedBox(height: Space.s12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.splitsDetailTotal,
                        style: text.titleSmall,
                      ),
                    ),
                    AmountText(
                      Paise(e.paise),
                      size: AmountSize.small,
                      paise: e.paise % 100 != 0,
                    ),
                  ],
                ),
              ],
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

/// A dotted leader joining a name to its amount.
class _Dots extends CustomPainter {
  const _Dots(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final middle = size.center(Offset.zero).dy;
    for (var x = 1.0; x < size.width; x += SplitsTokens.dotStep) {
      canvas.drawCircle(Offset(x, middle), SplitsTokens.dotRadius, paint);
    }
  }

  @override
  bool shouldRepaint(_Dots old) => old.color != color;
}
