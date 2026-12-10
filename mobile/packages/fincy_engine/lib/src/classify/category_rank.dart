import 'dart:math' as math;

import '../domain/transaction.dart';
import '../engine.dart' show GroupStatus, LedgerEntry;
import '../insights/salary.dart' show istDaysFrom;
import 'classifier.dart' show CategorySource, GroupRole;

// One ranking of categories by the user's own use, shared by every picker and
// by the Home chips. Compared in this order:
//   1. choices the user made themselves (user decision or rule), each decayed
//      by age with a [_halfLifeDays] half-life, within [_choiceDays];
//   2. categorised spend payments in the last [_spendDays];
//   3. the order of the given keys (the app's default order).
const _halfLifeDays = 30;
const _choiceDays = 180;
const _spendDays = 90;

/// [categoryKeys] (the keys that exist now, in default order) best first by
/// how the user uses them in [entries]. A category nobody uses keeps its
/// default place after the used ones. Pure: [now] is given. Payments in a
/// category that no longer exists are ignored.
List<String> rankCategoriesByUse({
  required Iterable<LedgerEntry> entries,
  required Iterable<String> categoryKeys,
  required DateTime now,
}) {
  final keys = categoryKeys.toList();
  final choice = <String, double>{};
  final spend = <String, int>{};
  for (final e in entries) {
    final category = e.category;
    if (e.ledgerClass != LedgerClass.spend ||
        e.categorySource == CategorySource.none ||
        e.excluded ||
        (e.groupStatus == GroupStatus.clubbed &&
            e.groupRole == GroupRole.member) ||
        !keys.contains(category)) {
      continue;
    }
    final age = math.max(istDaysFrom(e.occurredAt, now), 0);
    if (age < _spendDays) spend[category] = (spend[category] ?? 0) + 1;
    final mine =
        e.categorySource == CategorySource.userTxn ||
        e.categorySource == CategorySource.userRule;
    if (mine && age < _choiceDays) {
      final w = math.pow(0.5, age / _halfLifeDays).toDouble();
      choice[category] = (choice[category] ?? 0) + w;
    }
  }
  final place = {for (var i = 0; i < keys.length; i++) keys[i]: i};
  return keys..sort((a, b) {
    final byChoice = (choice[b] ?? 0).compareTo(choice[a] ?? 0);
    if (byChoice != 0) return byChoice;
    final bySpend = (spend[b] ?? 0).compareTo(spend[a] ?? 0);
    return bySpend != 0 ? bySpend : place[a]!.compareTo(place[b]!);
  });
}
