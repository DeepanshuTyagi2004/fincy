import '../domain/transaction.dart';
import '../engine.dart' show GroupStatus, LedgerEntry;
import '../insights/salary.dart' show istDaysFrom;
import '../rules/rules.dart' show normalizeRulePattern;
import 'classifier.dart' show CategorySource, GroupRole;
import 'guess.dart';

/// A payee the user has not sorted yet: one card on Home.
final class CategoryQuestion {
  const CategoryQuestion({
    required this.key,
    required this.rulePattern,
    required this.txnIds,
    required this.shown,
    required this.count,
    required this.totalPaise,
    required this.guess,
    required this.guessReason,
    required this.guessWord,
    required this.likely,
    required this.snoozed,
  });

  /// The normalised payee key, or `txn:<id>` for a payment with no payee.
  final String key;

  /// What to pass to `upsertRule`; null when there is no payee.
  final String? rulePattern;

  /// The payee's uncategorised payments, newest first.
  final List<int> txnIds;

  /// The newest of them; the card shows it.
  final LedgerEntry shown;
  final int count;
  final int totalPaise;

  /// A category key, or null. Never sets a category.
  final String? guess;
  final GuessReason guessReason;

  /// The shop word behind a [GuessReason.shopWord] guess.
  final String? guessWord;

  /// Four unique category keys for the chips, the guess first.
  final List<String> likely;

  /// "Later" put this at the back of the stack.
  final bool snoozed;
}

const _recentDays = 7;
const _historyDays = 90;
const _likelyCount = 4;
const _fillers = ['food', 'groceries', 'shopping', 'other'];

// Today's payments are asked about by the payment alerts, not here (#146);
// they join Just paid the next IST day.
bool _isUncategorised(LedgerEntry e, DateTime now) =>
    e.ledgerClass == LedgerClass.spend &&
    e.categorySource == CategorySource.none &&
    !e.excluded &&
    !isClubbedMember(e) &&
    istDaysFrom(e.occurredAt, now) != 0;

bool isClubbedMember(LedgerEntry e) =>
    e.groupStatus == GroupStatus.clubbed && e.groupRole == GroupRole.member;

/// The categories the user sorted spend into in the last 90 days, most used
/// first; only keys in [categoryKeys] (the ones that exist now).
List<String> popularCategories(
  List<LedgerEntry> entries,
  Set<String> categoryKeys,
  DateTime now,
) {
  final usage = <String, int>{};
  for (final e in entries) {
    if (e.ledgerClass == LedgerClass.spend &&
        e.categorySource != CategorySource.none &&
        !e.excluded &&
        !isClubbedMember(e) &&
        istDaysFrom(e.occurredAt, now) < _historyDays) {
      usage[e.category] = (usage[e.category] ?? 0) + 1;
    }
  }
  return [
    for (final k in usage.keys)
      if (categoryKeys.contains(k)) k,
  ]..sort(
    (a, b) => usage[b]! != usage[a]! ? usage[b]! - usage[a]! : a.compareTo(b),
  );
}

/// Four unique category keys for the chips: [first] (a guess, or a payment's
/// current category), then the [popular] ones, then the fillers.
List<String> likelyCategories(String? first, List<String> popular) =>
    <String>{?first, ...popular, ..._fillers}.take(_likelyCount).toList();

int newestFirst(LedgerEntry a, LedgerEntry b) {
  final byTime = b.occurredAt.compareTo(a.occurredAt);
  return byTime != 0 ? byTime : b.id.compareTo(a.id);
}

/// One question per payee for every uncategorised spend payment in
/// [entries], ordered for the stack. Pure: [now] and [snoozes] (question key
/// to snooze time) are given. [payeeKeys] maps a payment id to the payee key
/// of the stored row itself (`payeeKeyOf` on its own UPI id and name), which
/// is what rules match on; a payment missing from it has no rule key even if
/// a scan gave it a payee to show. [categoryKeys] are the keys that exist now
/// (built-in and live custom ones); nothing else is ever suggested.
List<CategoryQuestion> buildCategoryQuestions({
  required List<LedgerEntry> entries,
  required Map<String, DateTime> snoozes,
  required Map<int, String> payeeKeys,
  required Set<String> categoryKeys,
  required DateTime now,
}) {
  final groups = <String, List<LedgerEntry>>{};
  for (final e in entries) {
    if (_isUncategorised(e, now)) {
      final payee = payeeKeys[e.id];
      final key = payee == null ? 'txn:${e.id}' : normalizeRulePattern(payee);
      groups.putIfAbsent(key, () => []).add(e);
    }
  }
  final popular = popularCategories(entries, categoryKeys, now);

  final questions = <CategoryQuestion>[
    for (final MapEntry(:key, value: rows) in groups.entries)
      _questionOf(key, rows, snoozes[key], popular, categoryKeys),
  ];
  final recent = <CategoryQuestion>[];
  final rest = <CategoryQuestion>[];
  final later = <CategoryQuestion>[];
  for (final q in questions) {
    if (q.snoozed) {
      later.add(q);
    } else if (istDaysFrom(q.shown.occurredAt, now) < _recentDays) {
      recent.add(q);
    } else {
      rest.add(q);
    }
  }
  recent.sort((a, b) => newestFirst(a.shown, b.shown));
  rest.sort((a, b) {
    final byTotal = b.totalPaise.compareTo(a.totalPaise);
    return byTotal != 0 ? byTotal : newestFirst(a.shown, b.shown);
  });
  later.sort((a, b) {
    final bySnooze = snoozes[a.key]!.compareTo(snoozes[b.key]!);
    return bySnooze != 0 ? bySnooze : a.key.compareTo(b.key);
  });
  return [...recent, ...rest, ...later];
}

CategoryQuestion _questionOf(
  String key,
  List<LedgerEntry> rows,
  DateTime? snoozedAt,
  List<String> popular,
  Set<String> categoryKeys,
) {
  rows.sort(newestFirst);
  final shown = rows.first;
  final guess = guessCategory(
    counterparty: shown.counterparty,
    upiId: shown.upiId,
  );
  final guessKey = guess.category;
  return CategoryQuestion(
    key: key,
    rulePattern: key.startsWith('txn:') ? null : key,
    txnIds: [for (final r in rows) r.id],
    shown: shown,
    count: rows.length,
    totalPaise: rows.fold(0, (sum, r) => sum + r.amount.value),
    guess: guessKey,
    guessReason: guess.reason,
    guessWord: guess.word,
    likely: likelyCategories(guessKey, popular),
    snoozed: snoozedAt != null && snoozedAt.isAfter(shown.occurredAt),
  );
}
