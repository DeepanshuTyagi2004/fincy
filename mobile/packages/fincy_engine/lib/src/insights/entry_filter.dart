import '../engine.dart' show LedgerEntry;
import 'period.dart' show DayKind, DayPart, InsightFilters, PayeeKind;

const Duration _istOffset = Duration(hours: 5, minutes: 30);

/// Whether [e] passes [f], by the same rules `periodSummary` applies to a
/// stored row (a null field matches everything), so a list of the entries that
/// pass sums to the figure a filtered summary shows. `insights_period_test`
/// checks the two agree.
bool entryMatchesInsightFilters(LedgerEntry e, InsightFilters f) {
  if (f.categories != null && !f.categories!.contains(e.category)) return false;
  if (f.payeeKind != null) {
    final kind = e.merchantId == null ? PayeeKind.person : PayeeKind.shop;
    if (kind != f.payeeKind) return false;
  }
  if (f.bank != null && e.bank != f.bank) return false;
  if (f.accountLast4 != null && e.accountLast4 != f.accountLast4) return false;
  if (f.method != null && e.method != f.method) return false;
  final ist = e.occurredAt.toUtc().add(_istOffset);
  if (f.dayKind != null) {
    final weekend = ist.weekday >= DateTime.saturday;
    if (weekend != (f.dayKind == DayKind.weekend)) return false;
  }
  return f.dayPart == null || _partOf(ist.hour) == f.dayPart;
}

DayPart _partOf(int hour) => hour < 6
    ? DayPart.night
    : hour < 12
    ? DayPart.morning
    : hour < 18
    ? DayPart.afternoon
    : DayPart.evening;
