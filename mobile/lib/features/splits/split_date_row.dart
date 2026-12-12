import 'package:flutter/material.dart';

import '../../app/format.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_card.dart';

/// The earliest day a split can be dated.
final splitFirstDay = DateTime(2000);

/// "Today", "Yesterday", or `6 Dec` (`6 Dec 2025` in another year). [day] and
/// [today] are calendar days with no time of day.
String splitDateText(AppLocalizations l10n, DateTime day, DateTime today) {
  final gap = DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime.utc(day.year, day.month, day.day)).inDays;
  if (gap == 0) return l10n.splitDateToday;
  if (gap == 1) return l10n.splitDateYesterday;
  final month = monthShort(day.month, l10n.localeName);
  return day.year == today.year
      ? l10n.splitDateDay(day.day, month)
      : l10n.splitDateDayYear(day.day, month, day.year);
}

/// The day the money was spent. A tap opens the date picker, up to [today]
/// (IST) and no earlier than 2000-01-01.
class SplitDateRow extends StatelessWidget {
  const SplitDateRow({
    super.key,
    required this.day,
    required this.today,
    required this.onChanged,
  });

  final DateTime day;
  final DateTime today;
  final ValueChanged<DateTime> onChanged;

  Future<void> _pick(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: day.isAfter(today) ? today : day,
      firstDate: splitFirstDay,
      lastDate: today,
    );
    if (picked == null) return;
    onChanged(DateTime(picked.year, picked.month, picked.day));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final value = splitDateText(l10n, day, today);
    return FincyCard(
      padding: FincyCard.inset,
      child: Semantics(
        button: true,
        label: '${l10n.splitDateLabel}: $value',
        excludeSemantics: true,
        child: InkWell(
          key: const ValueKey('split-date-row'),
          onTap: () => _pick(context),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Space.minTarget),
            child: Row(
              children: [
                const Icon(Icons.calendar_today_outlined),
                const SizedBox(width: Space.s12),
                Expanded(
                  child: Text(
                    value,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
