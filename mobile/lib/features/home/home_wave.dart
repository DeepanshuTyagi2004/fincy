import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';

import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/number_tokens.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/month_wave.dart';
import '../transaction/entry_display.dart';

/// The payments of the IST [month] on one side: spent, or received. A clubbed
/// group counts once, as its net.
List<LedgerEntry> wavePayments(
  List<LedgerEntry> entries,
  ({int year, int month}) month, {
  required bool received,
}) => [
  for (final e in entries)
    if (!e.excluded &&
        !e.isClubbedMember &&
        istNow(e.occurredAt).year == month.year &&
        istNow(e.occurredAt).month == month.month &&
        switch (e.txnKind) {
          TxnKind.spend => !received,
          TxnKind.received => received,
          TxnKind.linked =>
            e.direction == (received ? Direction.credit : Direction.debit),
          _ => false,
        })
      e,
];

/// The month as a wave with its day numbers under it.
class HomeWave extends StatelessWidget {
  const HomeWave({
    super.key,
    required this.month,
    required this.today,
    required this.payments,
    required this.picked,
    required this.onPicked,
    required this.received,
    required this.dayAmount,
  });

  final ({int year, int month}) month;
  final int today;
  final List<LedgerEntry> payments;
  final int? picked;
  final ValueChanged<int> onPicked;
  final bool received;
  final Paise Function(int day) dayAmount;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final locale = Localizations.localeOf(context).toString();
    final name = monthName(month.month, locale);
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    final masked = AmountMask.of(context);
    String date(int day) => '$day $name';
    final shown = picked ?? today;
    return Column(
      children: [
        MonthWave(
          key: ValueKey('wave-${month.year}-${month.month}-$received'),
          days: days,
          today: today,
          picked: picked,
          onPicked: onPicked,
          payments: [
            for (final e in payments)
              WavePayment(
                day: istNow(e.occurredAt).day,
                paise: e.amount.value,
                pigment: Pigments.of(e.category),
              ),
          ],
          semanticsLabel: received
              ? l10n.homeWaveReceived(name)
              : l10n.homeWaveSpent(name),
          dayLabel: (day) => masked
              ? date(day)
              : l10n.homeDayValue(date(day), formatRupees(dayAmount(day))),
        ),
        // Day numbers under the wave; the one shown is bright.
        ExcludeSemantics(
          child: SizedBox(
            height: MediaQuery.textScalerOf(context).scale(Space.s24),
            child: LayoutBuilder(
              builder: (context, box) {
                final step = (box.maxWidth - Space.screen * 2) / days;
                Widget at(int day, String text, {bool bright = false}) =>
                    Positioned(
                      left: Space.screen + (day - .5) * step,
                      child: FractionalTranslation(
                        translation: WaveTokens.labelShift,
                        child: Text(
                          text,
                          style: FincyType.s.copyWith(
                            color: bright ? colors.text : colors.soft,
                            fontWeight: bright ? FontWeight.w600 : null,
                          ),
                        ),
                      ),
                    );
                final word = picked == null ? l10n.transactionsToday : '$shown';
                final half = waveLabelWidth(context, word, strong: true) / 2;
                // A day gives way to the one shown when they would touch.
                bool clear(int day) =>
                    (day - shown).abs() > WaveTokens.nearDays &&
                    (day - shown).abs() * step >=
                        half + waveLabelWidth(context, '$day') / 2 + Space.s4;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (final day in [1, 8, 15, 23, days])
                      if (clear(day)) at(day, '$day'),
                    at(shown, word, bright: true),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
