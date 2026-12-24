import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../app/format.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_type.dart';
import '../app/theme/frame_tokens.dart';
import '../app/theme/number_tokens.dart';
import '../app/theme/tokens.dart';
import '../l10n/gen/app_localizations.dart';
import 'fincy_bottom_sheet.dart';
import 'fincy_button.dart';
import 'poster_text.dart';
import 'silk_panel.dart';

/// The one date picker (`docs/design/mono/studio/dates.js`), for one day.
///
/// Days are IST calendar days: pass `istDay(now)` as [today], and get back a
/// date with no time of day, or null when closed. Future days are off unless
/// [allowFuture]. [marked] is one more day to point out, named [markedLabel].
///
/// `final day = await showFincyDatePicker(context, today: istDay(now));`
Future<DateTime?> showFincyDatePicker(
  BuildContext context, {
  required DateTime today,
  DateTime? initial,
  DateTime? first,
  bool allowFuture = false,
  DateTime? marked,
  String? markedLabel,
  String? title,
  bool dayOnCard = false,
}) => showFincyBottomSheet<DateTime>(
  context,
  builder: (sheet) => FincyDatePicker(
    today: today,
    from: initial,
    first: first,
    allowFuture: allowFuture,
    marked: marked,
    markedLabel: markedLabel,
    title: title,
    dayOnCard: dayOnCard,
    onDone: (day, _) => Navigator.of(sheet).pop(day),
    onClose: () => Navigator.of(sheet).pop(),
  ),
);

/// What a range picker shows about the chosen days, [words] naming them. The
/// picker's button then reads "Show" and the same words.
typedef RangeSummary =
    Widget Function(BuildContext context, DateTimeRange range, String words);

/// The date picker for a range, both ends included (one day is a range too).
///
/// `final range = await showFincyDateRangePicker(context, today: istDay(now));`
Future<DateTimeRange?> showFincyDateRangePicker(
  BuildContext context, {
  required DateTime today,
  DateTimeRange? initial,
  DateTime? first,
  bool allowFuture = false,
  String? title,
  RangeSummary? summary,
}) => showFincyBottomSheet<DateTimeRange>(
  context,
  builder: (sheet) => FincyDatePicker(
    range: true,
    today: today,
    from: initial?.start,
    to: initial?.end,
    first: first,
    allowFuture: allowFuture,
    title: title,
    summary: summary,
    onDone: (from, to) =>
        Navigator.of(sheet).pop(DateTimeRange(start: from, end: to)),
    onClose: () => Navigator.of(sheet).pop(),
  ),
);

/// The picker's body: what is chosen in words, the month (its title jumps to
/// month and year), presets and Done. Use the `show…` functions above.
class FincyDatePicker extends StatefulWidget {
  const FincyDatePicker({
    super.key,
    required this.today,
    required this.onDone,
    required this.onClose,
    this.range = false,
    this.from,
    this.to,
    this.first,
    this.allowFuture = false,
    this.marked,
    this.markedLabel,
    this.title,
    this.summary,
    this.dayOnCard = false,
  });

  final DateTime today;
  final bool range;
  final DateTime? from;
  final DateTime? to;
  final DateTime? first;
  final bool allowFuture;
  final DateTime? marked;
  final String? markedLabel;
  final String? title;

  /// In place of the chosen days set large, for a range.
  final RangeSummary? summary;

  /// The chosen day set large on a silk card, its weekday under it.
  final bool dayOnCard;

  /// Both ends; the same day twice for a single date.
  final void Function(DateTime from, DateTime to) onDone;
  final VoidCallback onClose;

  @override
  State<FincyDatePicker> createState() => _FincyDatePickerState();
}

/// A calendar day as UTC midnight, so day sums never cross a clock change.
DateTime _day(DateTime d) => DateTime.utc(d.year, d.month, d.day);

DateTime _local(DateTime d) => DateTime(d.year, d.month, d.day);

class _FincyDatePickerState extends State<FincyDatePicker> {
  late final DateTime _today = _day(widget.today);
  late final DateTime _first = _day(
    widget.first ?? DateTime(DatePickerTokens.firstYear),
  );
  late final DateTime _last = widget.allowFuture
      // Day 0 of the next January: 31 December.
      ? DateTime.utc(_today.year + DatePickerTokens.futureYears + 1, 1, 0)
      : _today;

  late DateTime _from = _clamp(_day(widget.from ?? widget.today));
  late DateTime? _to = widget.range && widget.to != null
      ? _clamp(_day(widget.to!))
      : null;
  late DateTime _month = _monthOf(_to ?? _from);

  /// The next tap in a range sets its other end.
  bool _ending = false;

  /// Months of [_month]'s year show instead of its days.
  bool _jump = false;

  static DateTime _monthOf(DateTime d) => DateTime.utc(d.year, d.month);

  DateTime _clamp(DateTime d) => d.isBefore(_first)
      ? _first
      : d.isAfter(_last)
      ? _last
      : d;

  DateTime _clampMonth(DateTime m) => m.isBefore(_monthOf(_first))
      ? _monthOf(_first)
      : m.isAfter(_monthOf(_last))
      ? _monthOf(_last)
      : m;

  void _step(int by) => setState(
    () => _month = _clampMonth(
      DateTime.utc(
        _month.year + (_jump ? by : 0),
        _month.month + (_jump ? 0 : by),
      ),
    ),
  );

  void _tap(DateTime day) => setState(() {
    if (!widget.range) {
      _from = day;
    } else if (!_ending) {
      _from = day;
      _to = null;
      _ending = true;
    } else {
      if (day.isBefore(_from)) {
        _to = _from;
        _from = day;
      } else {
        _to = day;
      }
      _ending = false;
    }
  });

  void _preset(DateTime from, DateTime? to) => setState(() {
    _from = _clamp(from);
    _to = to == null ? null : _clamp(to);
    _ending = false;
    _jump = false;
    _month = _monthOf(_to ?? _from);
  });

  String _short(DateTime d, String locale) {
    final day = '${d.day} ${monthShort(d.month, locale)}';
    return d.year == _today.year ? day : '$day ${d.year}';
  }

  /// `Today`, `Yesterday` or `Mon 3 Dec` (with the year when it is another).
  String _name(DateTime d, AppLocalizations l10n, String locale) {
    final ago = _today.difference(d).inDays;
    if (ago == 0) return l10n.splitDateToday;
    if (ago == 1) return l10n.splitDateYesterday;
    return '${weekdayName(d.weekday, locale)} ${_short(d, locale)}';
  }

  String _says(AppLocalizations l10n, String locale) {
    final to = _to;
    if (widget.range && to == null) {
      return l10n.dateSpanOpen(_short(_from, locale));
    }
    if (to == null || to == _from) return _name(_from, l10n, locale);
    final sameMonth = _monthOf(to) == _monthOf(_from);
    return l10n.dateSpan(
      sameMonth ? '${_from.day}' : _short(_from, locale),
      _short(to, locale),
    );
  }

  List<(String, DateTime, DateTime?)> _presets(AppLocalizations l10n) {
    final yesterday = _today.subtract(const Duration(days: 1));
    final month = _monthOf(_today);
    final all = !widget.range
        ? [
            (l10n.splitDateToday, _today, null),
            (l10n.splitDateYesterday, yesterday, null),
          ]
        : widget.allowFuture
        ? <(String, DateTime, DateTime?)>[]
        : [
            (
              l10n.dateLast7,
              _today.subtract(const Duration(days: DateTime.daysPerWeek - 1)),
              _today,
            ),
            (l10n.dateThisMonth, month, _today),
            (
              l10n.dateLastMonth,
              DateTime.utc(month.year, month.month - 1),
              month.subtract(const Duration(days: 1)),
            ),
          ];
    return [
      for (final preset in all)
        if (!preset.$2.isBefore(_first)) preset,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final locale = Localizations.localeOf(context).toString();
    final presets = _presets(l10n);
    final summary = widget.summary;
    // One day is a range too, named as a day.
    final words = _to == null
        ? _name(_from, l10n, locale)
        : _says(l10n, locale);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: PosterText(
                  widget.title ??
                      (widget.range ? l10n.dateRangeTitle : l10n.datePickTitle),
                  style: FincyType.heading,
                ),
              ),
            ),
            IconButton(
              key: const ValueKey('date-close'),
              tooltip: l10n.dateClose,
              icon: const Icon(Icons.close_rounded),
              onPressed: widget.onClose,
            ),
          ],
        ),
        const SizedBox(height: Space.s8),
        Semantics(
          liveRegion: true,
          child: widget.dayOnCard
              ? _DayCard(
                  key: const ValueKey('date-card'),
                  day: '${_from.day} ${monthShort(_from.month, locale)}',
                  line: _from == widget.marked && widget.markedLabel != null
                      ? l10n.dateDayAndNote(
                          DateFormat.EEEE(locale).format(_from),
                          widget.markedLabel!,
                        )
                      : DateFormat.EEEE(locale).format(_from),
                )
              : summary == null
              ? Text(
                  _says(l10n, locale),
                  key: const ValueKey('date-says'),
                  style: FincyType.say34.copyWith(color: colors.text),
                  textScaler: MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: FrameTokens.posterMaxScale),
                )
              : summary(
                  context,
                  DateTimeRange(
                    start: _local(_from),
                    end: _local(_to ?? _from),
                  ),
                  words,
                ),
        ),
        const SizedBox(height: Space.s12),
        _bar(l10n, locale),
        if (_jump) _months(locale) else _days(l10n, locale),
        if (presets.isNotEmpty) ...[
          const SizedBox(height: Space.s8),
          // One line that scrolls, so the button stays in view.
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: Space.s8,
              children: [
                for (final (i, (label, from, to)) in presets.indexed)
                  ChoiceChip(
                    key: ValueKey('date-preset-$i'),
                    label: Text(label),
                    showCheckmark: false,
                    selected: _from == from && _to == to,
                    onSelected: (_) => _preset(from, to),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: Space.s16),
        FincyButton(
          key: const ValueKey('date-done'),
          label: summary == null ? l10n.dateDone : l10n.dateShow(words),
          onPressed: () => widget.onDone(_local(_from), _local(_to ?? _from)),
        ),
      ],
    );
  }

  Widget _bar(AppLocalizations l10n, String locale) {
    final title = _jump
        ? '${_month.year}'
        : '${monthName(_month.month, locale)} ${_month.year}';
    final canBack = _jump
        ? _month.year > _first.year
        : _month.isAfter(_monthOf(_first));
    final canNext = _jump
        ? _month.year < _last.year
        : _month.isBefore(_monthOf(_last));
    return Row(
      children: [
        IconButton(
          key: const ValueKey('date-prev'),
          tooltip: _jump ? l10n.datePrevYear : l10n.datePrevMonth,
          icon: const Icon(Icons.chevron_left_rounded),
          onPressed: canBack ? () => _step(-1) : null,
        ),
        Expanded(
          child: Semantics(
            expanded: _jump,
            child: TextButton(
              key: const ValueKey('date-title'),
              onPressed: () => setState(() => _jump = !_jump),
              child: Semantics(
                label:
                    '$title, ${_jump ? l10n.dateBackToDays : l10n.dateChooseMonth}',
                excludeSemantics: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(title, style: FincyType.heading),
                      Icon(
                        _jump
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        IconButton(
          key: const ValueKey('date-next'),
          tooltip: _jump ? l10n.dateNextYear : l10n.dateNextMonth,
          icon: const Icon(Icons.chevron_right_rounded),
          onPressed: canNext ? () => _step(1) : null,
        ),
      ],
    );
  }

  Widget _months(String locale) {
    final colors = context.fincyColors;
    Widget month(int number) {
      final start = DateTime.utc(_month.year, number);
      final enabled =
          !start.isBefore(_monthOf(_first)) && !start.isAfter(_last);
      final on = number == _month.month;
      return _Pick(
        key: ValueKey('date-month-$number'),
        label: monthName(number, locale),
        selected: on,
        fill: on ? colors.text : colors.press,
        ink: on ? colors.page : colors.text,
        radius: Radii.control,
        height: DatePickerTokens.monthHeight,
        onTap: enabled
            ? () => setState(() {
                _month = start;
                _jump = false;
              })
            : null,
        child: Text(monthShort(number, locale), style: FincyType.body),
      );
    }

    return Column(
      children: [
        for (
          var row = 0;
          row < DateTime.monthsPerYear;
          row += DatePickerTokens.monthColumns
        )
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.s4),
            child: Row(
              children: [
                for (var i = 1; i <= DatePickerTokens.monthColumns; i++) ...[
                  if (i > 1) const SizedBox(width: Space.s8),
                  Expanded(child: month(row + i)),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _days(AppLocalizations l10n, String locale) {
    final colors = context.fincyColors;
    final lead = _month.weekday - DateTime.monday;
    final length = DateTime.utc(_month.year, _month.month + 1, 0).day;
    final marked = widget.marked == null ? null : _day(widget.marked!);

    Widget cell(int index) {
      final number = index - lead + 1;
      if (number < 1 || number > length) {
        return const SizedBox(height: Space.minTarget);
      }
      final date = DateTime.utc(_month.year, _month.month, number);
      final enabled = !date.isBefore(_first) && !date.isAfter(_last);
      final edge = date == _from || date == _to;
      final inside = _to != null && date.isAfter(_from) && date.isBefore(_to!);
      final name = l10n.calendarDayTitle(
        weekdayName(date.weekday, locale, full: true),
        '$number',
        monthName(date.month, locale),
      );
      return _Pick(
        key: ValueKey('date-day-$number'),
        label: date == marked && widget.markedLabel != null
            ? l10n.dateMarked(name, widget.markedLabel!)
            : name,
        selected: edge,
        fill: edge
            ? colors.text
            : inside
            ? colors.press
            : null,
        ink: edge
            ? colors.page
            : enabled
            ? colors.text
            : colors.faint,
        radius: inside ? 0 : DatePickerTokens.dayRadius,
        height: Space.minTarget,
        onTap: enabled ? () => _tap(date) : null,
        child: Text(
          '$number',
          style: FincyType.body.copyWith(
            decoration: date == _today || date == marked
                ? TextDecoration.underline
                : null,
            decorationStyle: date == marked ? TextDecorationStyle.double : null,
          ),
        ),
      );
    }

    return Column(
      children: [
        ExcludeSemantics(
          child: Row(
            children: [
              for (var d = 1; d <= DateTime.daysPerWeek; d++)
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      weekdayName(d, locale),
                      style: FincyType.s.copyWith(color: colors.soft),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: Space.s4),
        // Always six weeks, so the sheet keeps its height month to month.
        for (var week = 0; week < DatePickerTokens.weeks; week++)
          Row(
            children: [
              for (var d = 0; d < DateTime.daysPerWeek; d++)
                Expanded(child: cell(week * DateTime.daysPerWeek + d)),
            ],
          ),
      ],
    );
  }
}

/// A day or a month to tap.
class _Pick extends StatelessWidget {
  const _Pick({
    super.key,
    required this.label,
    required this.selected,
    required this.fill,
    required this.ink,
    required this.radius,
    required this.height,
    required this.onTap,
    required this.child,
  });

  final String label;
  final bool selected;
  final Color? fill;
  final Color ink;
  final double radius;
  final double height;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    selected: selected,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: Material(
      type: fill == null ? MaterialType.transparency : MaterialType.canvas,
      color: fill,
      borderRadius: BorderRadius.circular(radius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox(
          height: height,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: DefaultTextStyle.merge(
                style: TextStyle(color: ink),
                child: child,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _DayCard extends StatelessWidget {
  const _DayCard({super.key, required this.day, required this.line});

  final String day;
  final String line;

  @override
  Widget build(BuildContext context) => SilkPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          day,
          style: FincyType.say48,
          textScaler: MediaQuery.textScalerOf(
            context,
          ).clamp(maxScaleFactor: FrameTokens.posterMaxScale),
        ),
        const SizedBox(height: Space.s4),
        Text(line, style: FincyType.p),
      ],
    ),
  );
}
