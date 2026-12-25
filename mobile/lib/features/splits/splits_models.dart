import 'split_math.dart' show openPaise;

/// A group as listed by `GET /v1/groups`.
class Group {
  const Group({
    required this.id,
    required this.name,
    required this.memberCount,
    this.photoFileId,
  });

  factory Group.fromJson(Map<String, Object?> json) => Group(
    id: json['id']! as String,
    name: json['name']! as String,
    memberCount: json['memberCount']! as int,
    photoFileId: json['photoFileId'] as String?,
  );

  final String id;
  final String name;
  final int memberCount;
  final String? photoFileId;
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
    required this.occurredOn,
    this.groupId,
    this.updatedBy,
    this.deleted = false,
    this.deletedBy,
    this.fileIds = const [],
    this.updatedAt,
  });

  /// Older answers may lack the newer fields: [occurredOn] falls back to the
  /// date part of `createdAt`, [fileIds] to none, [deleted] to false.
  factory Expense.fromJson(Map<String, Object?> json) {
    final createdAt = DateTime.parse(json['createdAt']! as String);
    final on = json['occurredOn'] as String?;
    return Expense(
      id: json['id']! as String,
      groupId: json['groupId'] as String?,
      paise: json['paise']! as int,
      note: json['note'] as String?,
      payerUserId: json['payerUserId']! as String,
      createdBy: json['createdBy']! as String,
      updatedBy: json['updatedBy'] as String?,
      shares: [
        for (final s in json['shares']! as List<Object?>)
          Share.fromJson(s! as Map<String, Object?>),
      ],
      createdAt: createdAt,
      occurredOn: on == null
          ? DateTime(createdAt.year, createdAt.month, createdAt.day)
          : DateTime.parse(on),
      deleted: json['deleted'] as bool? ?? false,
      deletedBy: json['deletedBy'] as String?,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? ''),
      fileIds: [
        for (final f in json['fileIds'] as List<Object?>? ?? const [])
          f! as String,
      ],
    );
  }

  final String id;
  final String? groupId;
  final int paise;
  final String? note;
  final String payerUserId;
  final String createdBy;
  final String? updatedBy;
  final List<Share> shares;
  final DateTime createdAt;

  /// The calendar day the money was spent (a date, no time of day).
  final DateTime occurredOn;
  final bool deleted;
  final String? deletedBy;
  final List<String> fileIds;

  /// When the server last changed it; null from a server that does not say.
  final DateTime? updatedAt;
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

/// One slice of a person's net: a group, or (`groupId` null) one-to-one splits and settlements.
class BalancePart {
  const BalancePart({required this.netPaise, this.groupId, this.groupName});

  factory BalancePart.fromJson(Map<String, Object?> json) => BalancePart(
    groupId: json['groupId'] as String?,
    groupName: json['groupName'] as String?,
    netPaise: json['netPaise']! as int,
  );

  final String? groupId;
  final String? groupName;
  final int netPaise;
}

/// `GET /v1/balances/breakdown`: one person's net and where it comes from.
class BalanceBreakdown {
  const BalanceBreakdown({
    required this.userId,
    required this.name,
    required this.orbHue,
    required this.netPaise,
    required this.parts,
  });

  factory BalanceBreakdown.fromJson(Map<String, Object?> json) =>
      BalanceBreakdown(
        userId: json['userId']! as String,
        name: json['name']! as String,
        orbHue: json['orbHue'] as String?,
        netPaise: json['netPaise']! as int,
        parts: [
          for (final p in json['parts']! as List<Object?>)
            BalancePart.fromJson(p! as Map<String, Object?>),
        ],
      );

  final String userId;
  final String name;
  final String? orbHue;
  final int netPaise;
  final List<BalancePart> parts;
}

class GroupDetail {
  const GroupDetail({
    required this.id,
    required this.name,
    required this.members,
    required this.expenses,
    required this.balances,
    this.photoFileId,
    this.pendingInvites = const [],
    this.formerMembers = const [],
    this.nextBefore,
  });

  factory GroupDetail.fromJson(Map<String, Object?> json) => GroupDetail(
    id: json['id']! as String,
    name: json['name']! as String,
    photoFileId: json['photoFileId'] as String?,
    nextBefore: json['nextBefore'] as String?,
    pendingInvites: [
      for (final p in json['pendingInvites'] as List<Object?>? ?? const [])
        PendingInvite.fromJson(p! as Map<String, Object?>),
    ],
    members: [
      for (final m in json['members']! as List<Object?>)
        Member.fromJson(m! as Map<String, Object?>),
    ],
    formerMembers: [
      for (final m in json['formerMembers'] as List<Object?>? ?? const [])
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
  final String? photoFileId;
  final List<Member> members;

  /// People who left, only to name them in the history.
  final List<Member> formerMembers;

  /// People invited to the group who have not accepted yet.
  final List<PendingInvite> pendingInvites;
  final List<Expense> expenses;

  /// Cursor for the next page of expenses, null when this is the last.
  final String? nextBefore;
  final List<Balance> balances;

  int get net => openPaise(balances.fold(0, (sum, b) => sum + b.netPaise));
}

/// Someone invited to a group who has not answered yet.
class PendingInvite {
  const PendingInvite({
    required this.inviteId,
    required this.userId,
    required this.name,
    this.orbHue,
  });

  factory PendingInvite.fromJson(Map<String, Object?> json) => PendingInvite(
    inviteId: json['inviteId']! as String,
    userId: json['userId']! as String,
    name: json['name']! as String,
    orbHue: json['orbHue'] as String?,
  );

  final String inviteId;
  final String userId;
  final String name;
  final String? orbHue;
}

/// `GET /v1/balances/summary`, all int paise.
class BalanceSummary {
  const BalanceSummary({
    required this.owedToYou,
    required this.youOwe,
    required this.lentThisMonth,
    required this.borrowedThisMonth,
  });

  factory BalanceSummary.fromJson(Map<String, Object?> json) => BalanceSummary(
    owedToYou: json['owedToYouPaise']! as int,
    youOwe: json['youOwePaise']! as int,
    lentThisMonth: json['lentThisMonthPaise']! as int,
    borrowedThisMonth: json['borrowedThisMonthPaise']! as int,
  );

  final int owedToYou;
  final int youOwe;
  final int lentThisMonth;
  final int borrowedThisMonth;
}

/// One page of splits from `GET /v1/splits`.
class ExpensePage {
  const ExpensePage({required this.items, this.nextBefore});

  factory ExpensePage.fromJson(Map<String, Object?> json) => ExpensePage(
    items: [
      for (final e in json['items']! as List<Object?>)
        Expense.fromJson(e! as Map<String, Object?>),
    ],
    nextBefore: json['nextBefore'] as String?,
  );

  final List<Expense> items;
  final String? nextBefore;
}

/// A settle-up (`SettlementDto` in the API contract): money that changed hands
/// between the user and one person. [paid] is from the user's view: true when
/// the user paid them.
class Settlement {
  const Settlement({
    required this.id,
    required this.fromUserId,
    required this.toUserId,
    required this.paise,
    required this.occurredOn,
    required this.createdBy,
    required this.createdAt,
    this.withUserId,
    this.paid,
    this.groupId,
    this.note,
    this.deleted = false,
    this.settleUpId,
  });

  factory Settlement.fromJson(Map<String, Object?> json) => Settlement(
    id: json['id']! as String,
    groupId: json['groupId'] as String?,
    fromUserId: json['fromUserId']! as String,
    toUserId: json['toUserId']! as String,
    withUserId: json['withUserId'] as String?,
    paid: switch (json['direction']) {
      'paid' => true,
      'received' => false,
      _ => null,
    },
    paise: json['paise']! as int,
    occurredOn: DateTime.parse(json['occurredOn']! as String),
    note: json['note'] as String?,
    createdBy: json['createdBy']! as String,
    createdAt: DateTime.parse(json['createdAt']! as String),
    deleted: json['deleted'] as bool? ?? false,
    settleUpId: json['settleUpId'] as String?,
  );

  final String id;
  final String? groupId;

  /// Who paid and who received.
  final String fromUserId;
  final String toUserId;

  /// The other party from the user's view; null when the user is not a party
  /// (a group lists every settle-up in it).
  final String? withUserId;

  /// True when the user paid, false when the user was paid; null when the user
  /// is not a party.
  final bool? paid;
  final int paise;

  /// Whether the user is a party: only a party can delete it.
  bool get isParty => withUserId != null;

  /// Set when one settle-up was divided over several groups: the id of the
  /// whole, which every row of it carries. Deleting one row deletes them all.
  final String? settleUpId;

  /// The id a payment on this phone is linked to.
  String get linkId => settleUpId ?? id;

  /// The calendar day the money changed hands (a date, no time of day).
  final DateTime occurredOn;
  final String? note;
  final String createdBy;
  final DateTime createdAt;
  final bool deleted;
}

/// One page of settle-ups from `GET /v1/settlements`.
class SettlementPage {
  const SettlementPage({required this.items, this.nextBefore});

  factory SettlementPage.fromJson(Map<String, Object?> json) => SettlementPage(
    items: [
      for (final s in json['items']! as List<Object?>)
        Settlement.fromJson(s! as Map<String, Object?>),
    ],
    nextBefore: json['nextBefore'] as String?,
  );

  final List<Settlement> items;
  final String? nextBefore;
}

/// A group or connection invite.
class Invite {
  const Invite({
    required this.id,
    required this.inviter,
    required this.invitee,
    required this.status,
    required this.createdAt,
    this.groupId,
    this.groupName,
    this.groupPhotoFileId,
  });

  factory Invite.fromJson(Map<String, Object?> json) => Invite(
    id: json['id']! as String,
    groupId: json['groupId'] as String?,
    groupName: json['groupName'] as String?,
    groupPhotoFileId: json['groupPhotoFileId'] as String?,
    inviter: Member.fromJson(json['inviter']! as Map<String, Object?>),
    invitee: Member.fromJson(json['invitee']! as Map<String, Object?>),
    status: json['status']! as String,
    createdAt: DateTime.parse(json['createdAt']! as String),
  );

  final String id;
  final String? groupId;
  final String? groupName;
  final String? groupPhotoFileId;
  final Member inviter;
  final Member invitee;
  final String status;
  final DateTime createdAt;
}

/// `GET /v1/invites`.
class InviteInbox {
  const InviteInbox({required this.incoming, required this.outgoing});

  factory InviteInbox.fromJson(Map<String, Object?> json) => InviteInbox(
    incoming: _invites(json['incoming']),
    outgoing: _invites(json['outgoing']),
  );

  final List<Invite> incoming;
  final List<Invite> outgoing;
}

List<Invite> _invites(Object? list) => [
  for (final i in list! as List<Object?>)
    Invite.fromJson(i! as Map<String, Object?>),
];

/// Answer of `POST /v1/people/lookup`.
sealed class PersonLookup {
  const PersonLookup();

  factory PersonLookup.fromJson(Map<String, Object?> json) =>
      json['onFincy'] == true
      ? OnFincy(Member.fromJson(json))
      : json['self'] == true
      ? const SelfLookup()
      : const NotOnFincy();
}

class OnFincy extends PersonLookup {
  const OnFincy(this.member);

  final Member member;
}

/// The number looked up is the caller's own.
class SelfLookup extends PersonLookup {
  const SelfLookup();
}

class NotOnFincy extends PersonLookup {
  const NotOnFincy();
}

/// Answer of `POST /v1/splits`: the server decides, the client never counts.
sealed class SplitOutcome {
  const SplitOutcome();
}

class SplitSaved extends SplitOutcome {
  const SplitSaved(this.expense);

  final Expense expense;
}

/// 409 `countdown_required`: wait for a ticket first.
class SplitNeedsCountdown extends SplitOutcome {
  const SplitNeedsCountdown();
}

/// 402 `split_limit`: the free daily limit is used.
class SplitLimitReached extends SplitOutcome {
  const SplitLimitReached();
}

/// The longest group name the server takes.
const int groupNameMaxLength = 60;
