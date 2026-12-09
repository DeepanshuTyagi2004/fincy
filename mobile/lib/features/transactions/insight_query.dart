import 'package:fincy_engine/fincy_engine.dart';

/// Route query keys of the Compare filters a transactions link carries.
const _categories = 'cats';
const _payeeKind = 'pk';
const _bank = 'bank';
const _method = 'method';
const _dayKind = 'daykind';
const _dayPart = 'part';

/// The query parameters that carry [f] into a transactions link, so the list
/// applies the same filters the figure it opens was computed with. Only set
/// fields are written.
Map<String, String> insightQuery(InsightFilters f) => {
  if (f.categories != null) _categories: f.categories!.join(','),
  if (f.payeeKind != null) _payeeKind: f.payeeKind!.name,
  _bank: ?f.bank,
  if (f.method != null) _method: f.method!.name,
  if (f.dayKind != null) _dayKind: f.dayKind!.name,
  if (f.dayPart != null) _dayPart: f.dayPart!.name,
};

/// The filters [insightQuery] wrote, or null when the link has none. A value
/// that does not parse is left out.
InsightFilters? insightFromQuery(Map<String, String> q) {
  final categories = q[_categories]
      ?.split(',')
      .where((c) => c.isNotEmpty)
      .toSet();
  final filters = InsightFilters(
    categories: categories == null || categories.isEmpty ? null : categories,
    payeeKind: PayeeKind.values.asNameMap()[q[_payeeKind]],
    bank: q[_bank],
    method: PaymentMethod.values.asNameMap()[q[_method]],
    dayKind: DayKind.values.asNameMap()[q[_dayKind]],
    dayPart: DayPart.values.asNameMap()[q[_dayPart]],
  );
  return insightQuery(filters).isEmpty ? null : filters;
}
