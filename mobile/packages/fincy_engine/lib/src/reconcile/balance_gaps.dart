import '../domain/accounts.dart';
import '../domain/money.dart';
import '../domain/transaction.dart';

/// Money that moved in an account between two bank messages without any row
/// Fincy saw: the second message's balance is not the first's plus the rows
/// in between.
final class BalanceGap {
  const BalanceGap({
    required this.bank,
    required this.accountLast4,
    required this.amount,
    required this.direction,
    required this.from,
    required this.to,
    required this.fromEventId,
    required this.toEventId,
  });

  final String bank;
  final String accountLast4;

  /// Always positive.
  final Paise amount;

  /// [Direction.credit]: the account holds more than Fincy saw arrive.
  final Direction direction;

  /// When the two bounding messages were received (UTC).
  final DateTime from, to;
  final int fromEventId, toEventId;
}

/// The balance a bank message quoted for an account.
final class BalanceSnapshot {
  const BalanceSnapshot({
    required this.eventId,
    required this.bank,
    required this.accountLast4,
    required this.at,
    required this.balance,
  });

  final int eventId;
  final String bank;
  final String accountLast4;
  final DateTime at;
  final Paise balance;
}

/// A ledger row as the detector sees it: signed amount (credit +, debit -).
final class LedgerMove {
  const LedgerMove({
    required this.signed,
    required this.bank,
    required this.accountLast4,
    required this.at,
    required this.eventIds,
  });

  final Paise signed;
  final String bank;
  final String? accountLast4;
  final DateTime at;
  final Set<int> eventIds;
}

const _minGap = 100;
const _maxAge = Duration(days: 90);

/// Gaps in a run that cancel out are ordering noise only when the run is this
/// short: messages that arrive out of order are all about one moment.
const _noiseSpan = Duration(hours: 1);

/// Moves of one bucket sorted by time, with prefix sums of the signed amounts.
final class _Bucket {
  _Bucket(List<LedgerMove> moves)
    : moves = [...moves]..sort((a, b) => a.at.compareTo(b.at)) {
    prefix = List<int>.filled(this.moves.length + 1, 0);
    for (var i = 0; i < this.moves.length; i++) {
      prefix[i + 1] = prefix[i] + this.moves[i].signed.value;
      for (final id in this.moves[i].eventIds) {
        (byEvent[id] ??= []).add(i);
      }
    }
  }

  final List<LedgerMove> moves;
  late final List<int> prefix;
  final Map<int, List<int>> byEvent = {};

  /// Index of the first move strictly after [t].
  int after(DateTime t) {
    var lo = 0, hi = moves.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (moves[mid].at.isAfter(t)) {
        hi = mid;
      } else {
        lo = mid + 1;
      }
    }
    return lo;
  }
}

/// Open gaps, newest `to` first. [snapshots] must be ordered by time, then id.
/// [dismissed] holds (fromEventId, toEventId) pairs. [isUnknownBank] says a
/// bank name is a placeholder (an app notification names no real bank).
List<BalanceGap> findBalanceGaps(
  List<BalanceSnapshot> snapshots,
  List<LedgerMove> moves,
  Set<(int, int)> dismissed,
  DateTime now, {
  required bool Function(String bank) isUnknownBank,
}) {
  final groups = <List<BalanceSnapshot>>[];
  for (final s in snapshots) {
    final group = groups
        .where(
          (g) =>
              g.first.bank == s.bank &&
              sameAccount(g.first.accountLast4, s.accountLast4),
        )
        .firstOrNull;
    if (group == null) {
      groups.add([s]);
    } else {
      group.add(s);
    }
  }

  final cutoff = now.subtract(_maxAge);
  final accountless = <String, List<LedgerMove>>{};
  final withAccount = <LedgerMove>[];
  for (final m in moves) {
    if (m.accountLast4 == null) {
      (accountless[m.bank] ??= []).add(m);
    } else {
      withAccount.add(m);
    }
  }
  final accountlessBuckets = {
    for (final e in accountless.entries) e.key: _Bucket(e.value),
  };

  final found = <BalanceGap>[];
  for (final group in groups) {
    final first = group.first;
    final bucket = _Bucket([
      for (final m in withAccount)
        if (m.bank == first.bank &&
            sameAccount(m.accountLast4, first.accountLast4))
          m,
    ]);
    final loose = [
      for (final e in accountlessBuckets.entries)
        if (e.key == first.bank || isUnknownBank(e.key)) e.value,
    ];
    // Pairs older than the window are never shown; keep one before the first
    // shown pair for the opposite-gap check.
    var start = 0;
    while (start + 1 < group.length && group[start + 1].at.isBefore(cutoff)) {
      start++;
    }
    final from = start > 0 ? start - 1 : 0;
    final gaps = <int>[
      for (var i = from; i + 1 < group.length; i++)
        _gapBetween(group[i], group[i + 1], bucket, loose),
    ];
    final noise = _noiseGaps(gaps, [for (final s in group) s.at], from);
    for (var k = 0; k < gaps.length; k++) {
      final g = gaps[k];
      if (g == 0) continue;
      final undone =
          (k + 1 < gaps.length && gaps[k + 1] == -g) ||
          (k > 0 && gaps[k - 1] == -g) ||
          noise.contains(k);
      if (undone || g.abs() < _minGap) continue;
      final s1 = group[from + k], s2 = group[from + k + 1];
      if (s2.at.isBefore(cutoff)) continue;
      if (dismissed.contains((s1.eventId, s2.eventId))) continue;
      found.add(
        BalanceGap(
          bank: s2.bank,
          accountLast4: s2.accountLast4,
          amount: Paise(g.abs()),
          direction: g > 0 ? Direction.credit : Direction.debit,
          from: s1.at.toUtc(),
          to: s2.at.toUtc(),
          fromEventId: s1.eventId,
          toEventId: s2.eventId,
        ),
      );
    }
  }
  found.sort((a, b) => b.to.compareTo(a.to));
  return found;
}

/// The indexes of [gaps] inside a run of consecutive non-zero gaps that sums
/// to zero, whose first message and last message are within [_noiseSpan].
/// Gap k lies between the messages at `times[from + k]` and `times[from + k +
/// 1]`.
Set<int> _noiseGaps(List<int> gaps, List<DateTime> times, int from) {
  final noise = <int>{};
  for (var s = 0; s < gaps.length; s++) {
    var sum = 0;
    for (var e = s; e < gaps.length && gaps[e] != 0; e++) {
      if (times[from + e + 1].difference(times[from + s]) > _noiseSpan) break;
      sum += gaps[e];
      if (sum == 0) noise.addAll([for (var k = s; k <= e; k++) k]);
    }
  }
  return noise;
}

int _gapBetween(
  BalanceSnapshot s1,
  BalanceSnapshot s2,
  _Bucket bucket,
  List<_Bucket> loose,
) {
  final lo = bucket.after(s1.at), hi = bucket.after(s2.at);
  var sum = bucket.prefix[hi] - bucket.prefix[lo];
  final linkedTo2 = {...?bucket.byEvent[s2.eventId]};
  for (final i in linkedTo2) {
    if (i < lo || i >= hi) sum += bucket.moves[i].signed.value;
  }
  for (final i in {...?bucket.byEvent[s1.eventId]}) {
    if ((i >= lo && i < hi) || linkedTo2.contains(i)) {
      sum -= bucket.moves[i].signed.value;
    }
  }
  final gap = s2.balance.value - (s1.balance.value + sum);
  if (gap == 0) return 0;
  for (final b in loose) {
    for (var i = b.after(s1.at); i < b.after(s2.at); i++) {
      if (b.moves[i].signed.value == gap) return 0;
    }
  }
  return gap;
}
