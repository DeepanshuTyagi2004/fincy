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
import '../../widgets/day_heading.dart';
import 'calendar_providers.dart';
import 'day_payments.dart';

/// One day of [month] on one side, spent or [received]: its total and those
/// payments, with a step to the day before or after, up to [today].
Future<void> showDaySheet(
  BuildContext context, {
  required YearMonth month,
  required int day,
  required int today,
  required bool received,
}) => showFincyBottomSheet<void>(
  context,
  title: AppLocalizations.of(context).calendarDaySheet,
  builder: (_) => AmountMaskScope(
    child: _DaySheet(
      month: month,
      first: day,
      today: today,
      received: received,
    ),
  ),
);

class _DaySheet extends ConsumerStatefulWidget {
  const _DaySheet({
    required this.month,
    required this.first,
    required this.today,
    required this.received,
  });

  final YearMonth month;
  final int first;
  final int today;
  final bool received;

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
    final received = widget.received;
    final ledger = ref.watch(ledgerProvider).value ?? const <LedgerEntry>[];
    // The day's spend as the calendar counts it; money in, as its rows add up.
    final total = received
        ? Paise(
            dayEntries(
              ledger,
              month,
              _day,
              received: true,
            ).fold(0, (sum, e) => sum + e.amount.value),
          )
        : ref.watch(monthSpendProvider(month)).value?[_day] ?? const Paise(0);
    final date = dayLabel(
      l10n,
      locale,
      DateTime.utc(month.year, month.month, _day),
      now: ref.watch(nowProvider),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            '$date · ${received ? l10n.homeTabReceived : l10n.homeTabSpent}',
            style: FincyType.p.copyWith(color: colors.soft),
          ),
        ),
        Text(
          AmountMask.of(context) ? maskedAmount : formatRupees(total),
          style: FincyType.n60.copyWith(color: colors.text),
        ),
        const SizedBox(height: Space.s8),
        DayPayments(month: month, day: _day, received: received),
        const SizedBox(height: Space.s16),
        Row(
          children: [
            Expanded(
              child: FincyButton(
                key: const ValueKey('day-before'),
                label: l10n.calendarDayBefore,
                icon: Icons.chevron_left,
                kind: FincyButtonKind.secondary,
                onPressed: _day > 1 ? () => setState(() => _day--) : null,
              ),
            ),
            const SizedBox(width: Space.s8),
            Expanded(
              child: FincyButton(
                key: const ValueKey('day-after'),
                label: l10n.calendarDayAfter,
                trailingIcon: Icons.chevron_right,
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
