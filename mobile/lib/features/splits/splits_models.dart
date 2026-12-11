/// A group as listed by `GET /v1/groups`.
class Group {
  const Group({
    required this.id,
    required this.name,
    required this.memberCount,
  });

  factory Group.fromJson(Map<String, Object?> json) => Group(
    id: json['id']! as String,
    name: json['name']! as String,
    memberCount: json['memberCount']! as int,
  );

  final String id;
  final String name;
  final int memberCount;
}

/// A Fincy user in a group.
class Member {
  const Member({required this.userId, required this.name, this.orbHue});

  factory Member.fromJson(Map<String, Object?> json) => Member(
    userId: json['userId']! as String,
    name: json['name']! as String,
    orbHue: json['orbHue'] as String?,
  );

  final String userId;
  final String name;
  final String? orbHue;
}

class Share {
  const Share({required this.userId, required this.paise});

  factory Share.fromJson(Map<String, Object?> json) =>
      Share(userId: json['userId']! as String, paise: json['paise']! as int);

  final String userId;
  final int paise;
}

/// A saved split (`Split` in the API contract).
class Expense {
  const Expense({
    required this.id,
    required this.paise,
    required this.note,
    required this.payerUserId,
    required this.createdBy,
    required this.shares,
    required this.createdAt,
  });

  factory Expense.fromJson(Map<String, Object?> json) => Expense(
    id: json['id']! as String,
    paise: json['paise']! as int,
    note: json['note'] as String?,
    payerUserId: json['payerUserId']! as String,
    createdBy: json['createdBy']! as String,
    shares: [
      for (final s in json['shares']! as List<Object?>)
        Share.fromJson(s! as Map<String, Object?>),
    ],
    createdAt: DateTime.parse(json['createdAt']! as String),
  );

  final String id;
  final int paise;
  final String? note;
  final String payerUserId;
  final String createdBy;
  final List<Share> shares;
  final DateTime createdAt;
}

/// What one person owes: positive means they owe the user.
class Balance {
  const Balance({
    required this.userId,
    required this.name,
    required this.orbHue,
    required this.netPaise,
  });

  factory Balance.fromJson(Map<String, Object?> json) => Balance(
    userId: json['userId']! as String,
    name: json['name']! as String,
    orbHue: json['orbHue'] as String?,
    netPaise: json['netPaise']! as int,
  );

  final String userId;
  final String name;
  final String? orbHue;
  final int netPaise;
}

class GroupDetail {
  const GroupDetail({
    required this.id,
    required this.name,
    required this.members,
    required this.expenses,
    required this.balances,
  });

  factory GroupDetail.fromJson(Map<String, Object?> json) => GroupDetail(
    id: json['id']! as String,
    name: json['name']! as String,
    members: [
      for (final m in json['members']! as List<Object?>)
        Member.fromJson(m! as Map<String, Object?>),
    ],
    expenses: [
      for (final e in json['expenses']! as List<Object?>)
        Expense.fromJson(e! as Map<String, Object?>),
    ],
    balances: [
      for (final b in json['balances']! as List<Object?>)
        Balance.fromJson(b! as Map<String, Object?>),
    ],
  );

  final String id;
  final String name;
  final List<Member> members;
  final List<Expense> expenses;
  final List<Balance> balances;

  int get net => balances.fold(0, (sum, b) => sum + b.netPaise);
}

/// Answer of `POST /v1/splits`: the server decides, the client never counts.
sealed class SplitOutcome {
  const SplitOutcome();
}

class SplitSaved extends SplitOutcome {
  const SplitSaved();
}

/// 409 `countdown_required`: wait for a ticket first.
class SplitNeedsCountdown extends SplitOutcome {
  const SplitNeedsCountdown();
}

/// 402 `split_limit`: the free daily limit is used.
class SplitLimitReached extends SplitOutcome {
  const SplitLimitReached();
}
