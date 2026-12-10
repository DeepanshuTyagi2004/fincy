import 'dart:math' as math;

import '../domain/transaction.dart';
import '../engine.dart' show GroupStatus, LedgerEntry;
import '../insights/salary.dart' show istDaysFrom;
import '../rules/rules.dart' show normalizeRulePattern;
import 'classifier.dart' show CategorySource, GroupRole;
import 'guess.dart';
import 'merchants.dart' show cleanPayee;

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

  /// Four unique category keys for the chips, the guess first, then ranked
  /// for this payment by what the user chose for similar ones (see
  /// [_Profile]).
  final List<String> likely;

  /// "Later" put this at the back of the stack.
  final bool snoozed;
}

const _recentDays = 7;
const _historyDays = 90;
const _likelyCount = 4;
const _fillers = ['food', 'groceries', 'shopping', 'other'];

bool _isUncategorised(LedgerEntry e) =>
    e.ledgerClass == LedgerClass.spend &&
    e.categorySource == CategorySource.none &&
    !e.excluded &&
    !_isClubbedMember(e);

bool _isClubbedMember(LedgerEntry e) =>
    e.groupStatus == GroupStatus.clubbed && e.groupRole == GroupRole.member;

int _newestFirst(LedgerEntry a, LedgerEntry b) {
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
  final profile = _Profile(now, categoryKeys);
  for (final e in entries) {
    if (_isUncategorised(e)) {
      final payee = payeeKeys[e.id];
      final key = payee == null ? 'txn:${e.id}' : normalizeRulePattern(payee);
      groups.putIfAbsent(key, () => []).add(e);
    } else if (e.ledgerClass == LedgerClass.spend &&
        e.categorySource != CategorySource.none &&
        !e.excluded &&
        !_isClubbedMember(e)) {
      profile.learn(e);
    }
  }

  final questions = <CategoryQuestion>[
    for (final MapEntry(:key, value: rows) in groups.entries)
      _questionOf(key, rows, snoozes[key], profile),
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
  recent.sort((a, b) => _newestFirst(a.shown, b.shown));
  rest.sort((a, b) {
    final byTotal = b.totalPaise.compareTo(a.totalPaise);
    return byTotal != 0 ? byTotal : _newestFirst(a.shown, b.shown);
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
  _Profile profile,
) {
  rows.sort(_newestFirst);
  final shown = rows.first;
  final guess = guessCategory(
    counterparty: shown.counterparty,
    upiId: shown.upiId,
  );
  final guessKey = guess.category;
  final likely = <String>[?guessKey, ...profile.rank(shown), ..._fillers];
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
    likely: likely.toSet().take(_likelyCount).toList(),
    snoozed: snoozedAt != null && snoozedAt.isAfter(shown.occurredAt),
  );
}

// How the chips are ranked. Per category, for one payment:
//   score = _wPayee * payee + _wPattern * pattern + _wUsage * usage
// - payee: what the user themselves chose (user decision or rule) for
//   payments sharing a payee/UPI-handle word, each choice decayed by age
//   (half-life [_halfLifeDays]), plus a bonus when that choice was in the same
//   amount band, time-of-day band or weekday/weekend. The best word wins.
// - pattern: the share of the user's categorised spend in the same amount
//   band and time-of-day band (their own choices count double), damped when
//   that bucket is thin.
// - usage: overall use in [_historyDays], scaled below 1, only a tie-break.
// Ties break on the category key, so the order is deterministic.
const _wPayee = 4.0;
const _wPattern = 2.0;
const _wUsage = 0.1;
const _halfLifeDays = 30;
const _learnDays = 180;
const _ampBonus = 0.5;
const _timeBonus = 0.5;
const _dayBonus = 0.25;
const _userChoiceFactor = 2.0;
const _thinBucket = 3;
const _istShift = Duration(hours: 5, minutes: 30);
final _wordOnly = RegExp(r'^[a-z]{3,}$');
final _letterRuns = RegExp(r'[a-z]{3,}');

/// Amount band on a log scale: each band is three times the one before.
int _amountBand(int paise) =>
    (math.log(math.max(paise / 100, 1)) / math.log(3)).floor();

/// IST time of day: 0 night, 1 morning, 2 afternoon, 3 evening, 4 late.
int _timeBand(int hour) => switch (hour) {
  < 5 => 0,
  < 11 => 1,
  < 16 => 2,
  < 21 => 3,
  _ => 4,
};

/// Payee and UPI-handle words worth matching on, lower case, deduplicated.
Set<String> _wordsOf(LedgerEntry e) {
  final name = e.counterparty;
  final handle = e.upiId?.split('@').first.toLowerCase();
  return {
    if (name != null)
      for (final w in cleanPayee(name).toLowerCase().split(' '))
        if (_wordOnly.hasMatch(w)) w,
    if (handle != null)
      for (final m in _letterRuns.allMatches(handle)) m.group(0)!,
  };
}

/// A two-level tally: key, then category, to a summed weight.
final class _Tally {
  final _m = <String, Map<String, double>>{};

  void add(String key, String category, double w) {
    final inner = _m.putIfAbsent(key, () => {});
    inner[category] = (inner[category] ?? 0) + w;
  }

  Map<String, double>? of(String key) => _m[key];
}

/// The user's categorised spend, folded once per build and read per question.
final class _Profile {
  _Profile(this._now, this._valid);

  final DateTime _now;
  final Set<String> _valid;
  final _word = _Tally();
  final _wordAmp = _Tally();
  final _wordTime = _Tally();
  final _wordDay = _Tally();
  final _bucket = _Tally();
  final _bucketTotal = <String, double>{};
  final _usage = <String, int>{};

  void learn(LedgerEntry e) {
    final category = e.category;
    if (!_valid.contains(category)) return;
    final age = math.max(istDaysFrom(e.occurredAt, _now), 0);
    final ist = e.occurredAt.toUtc().add(_istShift);
    final amp = _amountBand(e.amount.value);
    final time = _timeBand(ist.hour);
    final weekend = ist.weekday >= DateTime.saturday;
    final mine =
        e.categorySource == CategorySource.userTxn ||
        e.categorySource == CategorySource.userRule;
    if (age < _historyDays) {
      _usage[category] = (_usage[category] ?? 0) + 1;
      final bucket = '$amp|$time';
      final w = mine ? _userChoiceFactor : 1.0;
      _bucket.add(bucket, category, w);
      _bucketTotal[bucket] = (_bucketTotal[bucket] ?? 0) + w;
    }
    if (mine && age < _learnDays) {
      final w = math.pow(0.5, age / _halfLifeDays).toDouble();
      for (final word in _wordsOf(e)) {
        _word.add(word, category, w);
        _wordAmp.add('$word|$amp', category, w);
        _wordTime.add('$word|$time', category, w);
        _wordDay.add('$word|$weekend', category, w);
      }
    }
  }

  /// Valid categories with a score above zero for [e], best first.
  List<String> rank(LedgerEntry e) {
    final ist = e.occurredAt.toUtc().add(_istShift);
    final amp = _amountBand(e.amount.value);
    final time = _timeBand(ist.hour);
    final weekend = ist.weekday >= DateTime.saturday;
    final score = <String, double>{};
    void bump(String category, double v) =>
        score[category] = (score[category] ?? 0) + v;

    final payee = <String, double>{};
    for (final word in _wordsOf(e)) {
      final base = _word.of(word);
      if (base == null) continue;
      final amps = _wordAmp.of('$word|$amp');
      final times = _wordTime.of('$word|$time');
      final days = _wordDay.of('$word|$weekend');
      for (final MapEntry(key: c, value: w) in base.entries) {
        final v =
            w +
            _ampBonus * (amps?[c] ?? 0) +
            _timeBonus * (times?[c] ?? 0) +
            _dayBonus * (days?[c] ?? 0);
        if (v > (payee[c] ?? 0)) payee[c] = v;
      }
    }
    for (final MapEntry(key: c, value: v) in payee.entries) {
      bump(c, _wPayee * v);
    }

    final bucketKey = '$amp|$time';
    final bucket = _bucket.of(bucketKey);
    if (bucket != null) {
      final total = _bucketTotal[bucketKey]!;
      final damp = math.min(1.0, total / _thinBucket);
      for (final MapEntry(key: c, value: w) in bucket.entries) {
        bump(c, _wPattern * damp * w / total);
      }
    }

    final top = _usage.values.fold(0, math.max);
    for (final MapEntry(key: c, value: n) in _usage.entries) {
      bump(c, _wUsage * n / top);
    }
    return score.keys.toList()..sort((a, b) {
      final byScore = score[b]!.compareTo(score[a]!);
      return byScore != 0 ? byScore : a.compareTo(b);
    });
  }
}
