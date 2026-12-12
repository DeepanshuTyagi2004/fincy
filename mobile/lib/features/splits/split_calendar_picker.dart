import 'package:flutter/material.dart';

import '../../app/format.dart';
import '../../app/theme/calendar_tokens.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';

/// The earliest day a split can be dated.
final splitFirstDay = DateTime(2000);

DateTime _date(DateTime d) => DateTime.utc(d.year, d.month, d.day);

/// Opens the split's date picker as a sheet: a month grid up to [today] (IST),
/// the chosen [day] and the [paymentDay] marked. Returns the chosen calendar
/// day (no time of day), or null when the sheet is dismissed.
Future<DateTime?> showSplitCalendar(
  BuildContext context, {
  required DateTime day,
  required DateTime today,
  DateTime? paymentDay,
}) => showFincyBottomSheet<DateTime>(
  context,
  builder: (sheet) => SplitCalendarPicker(
    day: day,
    today: today,
    paymentDay: paymentDay,
    onDone: (picked) => Navigator.of(sheet).pop(picked),
  ),
);

/// The picker's body: month title with arrows (no future month, nothing
/// before 2000), a Monday-first grid of days, Today and Yesterday chips and
/// Done. A tap on a day or a chip only chooses; Done hands the day back.
class SplitCalendarPicker extends StatefulWidget {
  const SplitCalendarPicker({
    super.key,
    required this.day,
    required this.today,
    required this.onDone,
    this.paymentDay,
  });

  final DateTime day;
  final DateTime today;
  final DateTime? paymentDay;
  final ValueChanged<DateTime> onDone;

  @override
  State<SplitCalendarPicker> createState() => _SplitCalendarPickerState();
}

class _SplitCalendarPickerState extends State<SplitCalendarPicker> {
  late DateTime _chosen = _clamp(_date(widget.day));
  late DateTime _month = DateTime.utc(_chosen.year, _chosen.month);

  DateTime get _today => _date(widget.today);

  DateTime _clamp(DateTime d) => d.isAfter(_today) ? _today : d;

  bool get _canPrev => _month.isAfter(_date(splitFirstDay));
  bool get _canNext => _month.isBefore(DateTime.utc(_today.year, _today.month));

  void _go(int months) =>
      setState(() => _month = DateTime.utc(_month.year, _month.month + months));

  void _choose(DateTime day) => setState(() {
    _chosen = day;
    _month = DateTime.utc(day.year, day.month);
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toString();
    final lead = _month.weekday - DateTime.monday;
    final length = DateTime.utc(_month.year, _month.month + 1, 0).day;
    final weeks =
        (lead + length + DateTime.daysPerWeek - 1) ~/ DateTime.daysPerWeek;
    final yesterday = _today.subtract(const Duration(days: 1));
    final payment = widget.paymentDay == null
        ? null
        : _date(widget.paymentDay!);

    Widget cell(int index) {
      final day = index - lead + 1;
      if (day < 1 || day > length) {
        return const SizedBox(height: Space.minTarget);
      }
      final date = DateTime.utc(_month.year, _month.month, day);
      return _DayCell(
        day: day,
        enabled: !date.isAfter(_today),
        selected: date == _chosen,
        isToday: date == _today,
        isPayment: date == payment,
        label: l10n.calendarDayTitle(
          weekdayName(date.weekday, locale, full: true),
          '$day',
          monthName(date.month, locale),
        ),
        paymentLabel: l10n.splitCalPaymentDay,
        onTap: () => _choose(date),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              key: const ValueKey('split-cal-prev'),
              tooltip: l10n.splitCalPrev,
              icon: const Icon(Icons.chevron_left_rounded),
              onPressed: _canPrev ? () => _go(-1) : null,
            ),
            Expanded(
              child: Semantics(
                header: true,
                liveRegion: true,
                child: Text(
                  '${monthName(_month.month, locale)} ${_month.year}',
                  key: const ValueKey('split-cal-title'),
                  textAlign: TextAlign.center,
                  style: text.titleMedium,
                ),
              ),
            ),
            IconButton(
              key: const ValueKey('split-cal-next'),
              tooltip: l10n.splitCalNext,
              icon: const Icon(Icons.chevron_right_rounded),
              onPressed: _canNext ? () => _go(1) : null,
            ),
          ],
        ),
        const SizedBox(height: Space.s8),
        ExcludeSemantics(
          child: Row(
            children: [
              for (var d = 1; d <= DateTime.daysPerWeek; d++)
                Expanded(
                  child: Center(
                    child: Text(
                      weekdayName(d, locale).characters.first,
                      style: text.labelSmall!.copyWith(color: colors.text3),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: CalendarTokens.headerGap),
        for (var w = 0; w < weeks; w++)
          Row(
            children: [
              for (var d = 0; d < DateTime.daysPerWeek; d++)
                Expanded(child: cell(w * DateTime.daysPerWeek + d)),
            ],
          ),
        const SizedBox(height: Space.s12),
        Wrap(
          spacing: Space.s8,
          runSpacing: Space.s8,
          children: [
            FilterChip(
              key: const ValueKey('split-cal-today'),
              label: Text(l10n.splitDateToday),
              selected: _chosen == _today,
              onSelected: (_) => _choose(_today),
            ),
            FilterChip(
              key: const ValueKey('split-cal-yesterday'),
              label: Text(l10n.splitDateYesterday),
              selected: _chosen == yesterday,
              onSelected: (_) => _choose(yesterday),
            ),
          ],
        ),
        const SizedBox(height: Space.s16),
        FincyButton(
          key: const ValueKey('split-cal-done'),
          kind: FincyButtonKind.outline,
          label: l10n.splitCalDone,
          onPressed: () =>
              widget.onDone(DateTime(_chosen.year, _chosen.month, _chosen.day)),
        ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.enabled,
    required this.selected,
    required this.isToday,
    required this.isPayment,
    required this.label,
    required this.paymentLabel,
    required this.onTap,
  });

  final int day;
  final bool enabled;
  final bool selected;
  final bool isToday;
  final bool isPayment;
  final String label;
  final String Function(String) paymentLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final tone = enabled
        ? colors.text
        : colors.text3.withValues(alpha: CalendarTokens.futureAlpha);
    final body = Stack(
      alignment: Alignment.center,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '$day',
            key: ValueKey('split-cal-num-$day'),
            style: text.bodyMedium!.copyWith(
              color: tone,
              fontWeight: isToday || selected ? FontWeight.w600 : null,
            ),
          ),
        ),
        if (isPayment)
          Positioned(
            bottom: Space.s4,
            child: DecoratedBox(
              key: ValueKey('split-cal-pay-$day'),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.accent,
              ),
              child: const SizedBox.square(dimension: CalendarTokens.pickerDot),
            ),
          ),
      ],
    );
    final face = SizedBox(
      height: Space.minTarget,
      child: Padding(
        padding: const EdgeInsets.all(CalendarTokens.pageCellPad),
        child: selected
            ? FincyCard(
                selected: true,
                radius: Radii.small,
                child: Center(child: body),
              )
            : DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(Radii.small),
                  border: isToday
                      ? Border.all(
                          color: colors.text,
                          width: CalendarTokens.ringWidth,
                        )
                      : null,
                ),
                child: Center(child: body),
              ),
      ),
    );
    return Semantics(
      button: enabled,
      enabled: enabled,
      selected: selected,
      label: isPayment ? paymentLabel(label) : label,
      excludeSemantics: true,
      onTap: enabled ? onTap : null,
      child: enabled
          ? InkWell(
              key: ValueKey('split-cal-day-$day'),
              borderRadius: BorderRadius.circular(Radii.small),
              onTap: onTap,
              child: face,
            )
          : face,
    );
  }
}
