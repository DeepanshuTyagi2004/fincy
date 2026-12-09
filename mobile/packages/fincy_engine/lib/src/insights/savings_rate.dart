import '../domain/time.dart';

const Duration _istShift = Duration(hours: 5, minutes: 30);

/// The last complete IST month before the one holding [nowUtc]: the window
/// every savings rate (Profile, Save more) is measured over.
({DateTime fromUtc, DateTime toUtc}) lastCompleteIstMonth(DateTime nowUtc) {
  final ist = nowUtc.toUtc().add(_istShift);
  // Month 0 rolls over into December of the year before.
  return istMonthRangeUtc(ist.year, ist.month - 1);
}

/// The share of [incomePaise] kept ([keptPaise] is income minus spend, so it
/// is negative in an overspent month), in whole percent rounded to the
/// nearest. Null when there is no income to compare with. The one rounding
/// rule of every savings rate.
int? savingsPercentOf(int keptPaise, int incomePaise) =>
    incomePaise <= 0 ? null : (keptPaise * 100 / incomePaise).round();
