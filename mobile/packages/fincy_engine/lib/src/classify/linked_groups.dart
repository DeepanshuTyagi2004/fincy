import '../domain/money.dart';
import '../domain/transaction.dart';

/// Payments with one counterparty join a group while each is within this of
/// the one before.
const linkMaxGap = Duration(hours: 72);

/// A group spans at most this long, first payment to last.
const linkMaxSpan = Duration(days: 7);

const linkMinMembers = 2;
const linkMaxMembers = 8;

/// What [findLinkedGroups] needs to know about one payment. The caller only
/// passes payments that count as spend or income: no transfer, card bill,
/// held guess or excluded row.
final class LinkTxn {
  const LinkTxn({
    required this.id,
    required this.amount,
    required this.direction,
    required this.at,
    required this.key,
  });

  final int id;
  final Paise amount;

  /// `debit` or `credit`.
  final Direction direction;
  final DateTime at;

  /// The counterparty: lower-cased UPI id, else payee name.
  final String key;
}

/// A set of payments that look like one exchange with one counterparty.
final class LinkedGroup {
  const LinkedGroup({
    required this.memberIds,
    required this.memberKey,
    required this.anchorId,
    required this.net,
    required this.netDirection,
  });

  /// Member ids, ascending.
  final List<int> memberIds;

  /// [memberIds] joined by commas. A new member makes a new key.
  final String memberKey;

  /// The earliest member; it carries the net when the group is clubbed.
  final int anchorId;

  /// Credits minus debits, as a positive amount.
  final Paise net;

  /// `credit` when more came in, `debit` when more went out, `unknown` when it
  /// nets to zero.
  final Direction netDirection;
}

/// Finds the groups in [txns]: 2 to 8 payments with one counterparty, both
/// directions present, each gap at most [linkMaxGap] and the whole span at
/// most [linkMaxSpan]. A longer run is cut into consecutive groups. Pure;
/// the result is ordered by anchor time.
List<LinkedGroup> findLinkedGroups(List<LinkTxn> txns) {
  final byKey = <String, List<LinkTxn>>{};
  for (final t in txns) {
    byKey.putIfAbsent(t.key, () => []).add(t);
  }
  final found = <LinkedGroup>[];
  final anchors = <int, LinkTxn>{};
  for (final list in byKey.values) {
    list.sort(_byTime);
    var run = <LinkTxn>[];
    void close() {
      final group = _groupOf(run);
      if (group != null) {
        found.add(group);
        anchors[group.anchorId] = run.first;
      }
      run = [];
    }

    for (final t in list) {
      if (run.isNotEmpty &&
          (t.at.difference(run.last.at) > linkMaxGap ||
              t.at.difference(run.first.at) > linkMaxSpan ||
              run.length == linkMaxMembers)) {
        close();
      }
      run.add(t);
    }
    close();
  }
  found.sort((a, b) => _byTime(anchors[a.anchorId]!, anchors[b.anchorId]!));
  return found;
}

int _byTime(LinkTxn a, LinkTxn b) {
  final byTime = a.at.compareTo(b.at);
  return byTime != 0 ? byTime : a.id.compareTo(b.id);
}

LinkedGroup? _groupOf(List<LinkTxn> run) {
  if (run.length < linkMinMembers) return null;
  final debits = run.where((t) => t.direction == Direction.debit);
  final credits = run.where((t) => t.direction == Direction.credit);
  if (debits.isEmpty || credits.isEmpty) return null;
  var net = 0;
  for (final t in credits) {
    net += t.amount.value;
  }
  for (final t in debits) {
    net -= t.amount.value;
  }
  final ids = [for (final t in run) t.id]..sort();
  return LinkedGroup(
    memberIds: ids,
    memberKey: ids.join(','),
    anchorId: run.first.id,
    net: Paise(net.abs()),
    netDirection: net > 0
        ? Direction.credit
        : net < 0
        ? Direction.debit
        : Direction.unknown,
  );
}
