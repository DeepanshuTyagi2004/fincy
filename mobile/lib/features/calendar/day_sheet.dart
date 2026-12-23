import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../linked/linked_providers.dart';
import '../transaction/transaction_row.dart';
import 'calendar_providers.dart';

/// One day of [month]: its total and payments, with a step to the day before
/// or after, up to [today].
Future<void> showDaySheet(
  BuildContext context, {
  required YearMonth month,
  required int day,
  required int today,
}) => showFincyBottomSheet<void>(
  context,
  title: AppLocalizations.of(context).calendarDaySheet,
  builder: (_) => AmountMaskScope(
    child: _DaySheet(month: month, first: day, today: today),
  ),
);

class _DaySheet extends ConsumerStatefulWidget {
  const _DaySheet({
    required this.month,
    required this.first,
    required this.today,
  });

  final YearMonth month;
  final int first;
  final int today;

  @override
  ConsumerState<_DaySheet> createState() => _DaySheetState();
}

class _DaySheetState extends ConsumerState<_DaySheet> {
  late int _day = widget.first;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final locale = Localizations.localeOf(context).toString();
    final month = widget.month;
    final from = istDayStartUtc(month.year, month.month, _day);
    final to = istDayStartUtc(month.year, month.month, _day + 1);
    final ledger = ref.watch(ledgerProvider).value ?? const <LedgerEntry>[];
    final linked = linkedCounts(ledger);
    final rows = [
      for (final e in withoutClubbedMembers(ledger))
        if (!e.occurredAt.isBefore(from) && e.occurredAt.isBefore(to)) e,
    ];
    final spent = ref.watch(monthSpendProvider(month)).value?[_day];
    final weekday = DateTime.utc(month.year, month.month, _day).weekday;
    final total = spent ?? const Paise(0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.calendarDayTitle(
            weekdayName(weekday, locale, full: true),
            '$_day',
            monthName(month.month, locale),
          ),
          style: FincyType.p.copyWith(color: colors.soft),
        ),
        Text(
          AmountMask.of(context) ? maskedAmount : formatRupees(total),
          style: FincyType.n60.copyWith(color: colors.text),
        ),
        const SizedBox(height: Space.s8),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.s16),
            child: Text(
              l10n.calendarNoSpending,
              style: FincyType.p.copyWith(color: colors.soft),
            ),
          )
        else
          for (final e in rows)
            TransactionRow(
              entry: e,
              now: ref.watch(nowProvider),
              linkedCount: linked[e.groupId],
              swipeToSplit: false,
            ),
        const SizedBox(height: Space.s16),
        Row(
          children: [
            Expanded(
              child: FincyButton(
                key: const ValueKey('day-before'),
                label: l10n.calendarDayBefore,
                kind: FincyButtonKind.secondary,
                onPressed: _day > 1 ? () => setState(() => _day--) : null,
              ),
            ),
            const SizedBox(width: Space.s8),
            Expanded(
              child: FincyButton(
                key: const ValueKey('day-after'),
                label: l10n.calendarDayAfter,
                kind: FincyButtonKind.secondary,
                onPressed: _day < widget.today
                    ? () => setState(() => _day++)
                    : null,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
