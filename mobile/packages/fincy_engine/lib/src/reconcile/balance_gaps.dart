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

  final found = <BalanceGap>[];
  for (final group in groups) {
    final gaps = <int>[
      for (var i = 1; i < group.length; i++)
        _gapBetween(group[i - 1], group[i], moves, isUnknownBank),
    ];
    for (var i = 0; i < gaps.length; i++) {
      final g = gaps[i];
      if (g == 0) continue;
      final undone =
          (i + 1 < gaps.length && gaps[i + 1] == -g) ||
          (i > 0 && gaps[i - 1] == -g);
      if (undone || g.abs() < _minGap) continue;
      final s1 = group[i], s2 = group[i + 1];
      if (s2.at.isBefore(now.subtract(_maxAge))) continue;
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

int _gapBetween(
  BalanceSnapshot s1,
  BalanceSnapshot s2,
  List<LedgerMove> moves,
  bool Function(String) isUnknownBank,
) {
  bool inRange(LedgerMove m) => m.at.isAfter(s1.at) && !m.at.isAfter(s2.at);
  final window = [
    for (final m in moves)
      if (m.accountLast4 != null &&
          m.bank == s1.bank &&
          sameAccount(m.accountLast4, s1.accountLast4) &&
          (inRange(m) || m.eventIds.contains(s2.eventId)) &&
          !m.eventIds.contains(s1.eventId))
        m,
  ];
  final gap =
      s2.balance.value -
      (s1.balance.value + window.fold<int>(0, (a, m) => a + m.signed.value));
  if (gap == 0) return 0;
  final explained = moves.any(
    (m) =>
        m.accountLast4 == null &&
        (m.bank == s1.bank || isUnknownBank(m.bank)) &&
        inRange(m) &&
        m.signed.value == gap,
  );
  return explained ? 0 : gap;
}
