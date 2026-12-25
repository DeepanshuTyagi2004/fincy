import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;

import '../../app/api/api_client.dart';
import '../../app/api/api_exception.dart';
import '../../app/api/api_providers.dart';
import '../../app/auth/auth_state.dart';
import '../../app/providers.dart' show YearMonth;
import 'people_repository.dart' show peopleProvider;
import 'splits_models.dart';

/// What `POST /v1/splits` takes. [ticket] and [waited] come after a countdown.
class SplitRequest {
  const SplitRequest({
    required this.groupId,
    required this.paise,
    required this.note,
    required this.payerUserId,
    required this.shares,
    this.ticket,
    this.occurredOn,
    this.fileIds = const [],
  });

  final String? groupId;
  final int paise;
  final String? note;
  final String payerUserId;
  final List<Share> shares;
  final String? ticket;

  /// The day the money was spent; null leaves it to the server (today, IST).
  final DateTime? occurredOn;
  final List<String> fileIds;

  /// The same request with the [ticket] from a finished countdown.
  SplitRequest withTicket(String ticket) => SplitRequest(
    groupId: groupId,
    paise: paise,
    note: note,
    payerUserId: payerUserId,
    shares: shares,
    ticket: ticket,
    occurredOn: occurredOn,
    fileIds: fileIds,
  );

  Map<String, Object?> toJson() => {
    'groupId': ?groupId,
    'paise': paise,
    if (note != null && note!.isNotEmpty) 'note': note,
    'payerUserId': payerUserId,
    'shares': [
      for (final s in shares) {'userId': s.userId, 'paise': s.paise},
    ],
    if (occurredOn != null) 'occurredOn': _date(occurredOn!),
    if (fileIds.isNotEmpty) 'fileIds': fileIds,
    if (ticket != null) ...{'ticket': ticket, 'waited': true},
  };

  /// The body of `PATCH /v1/splits/:id`: no group, no ticket, and only what
  /// differs from [from], the saved split. The server checks the people only
  /// when the money or the people change, so a note or photo edit still works
  /// after someone left the group. An empty note is sent as null so editing
  /// can clear it; [fileIds] replaces the photo set exactly.
  Map<String, Object?> toPatchJson(Expense from) {
    final savedShares = {for (final s in from.shares) s.userId: s.paise};
    final sameShares =
        savedShares.length == shares.length &&
        shares.every((s) => savedShares[s.userId] == s.paise);
    final noteNow = note == null || note!.isEmpty ? null : note;
    final noteWas = from.note == null || from.note!.isEmpty ? null : from.note;
    return {
      // The server wants the amount and the shares together.
      if (paise != from.paise || !sameShares) ...{
        'paise': paise,
        'shares': [
          for (final s in shares) {'userId': s.userId, 'paise': s.paise},
        ],
      },
      if (payerUserId != from.payerUserId) 'payerUserId': payerUserId,
      if (noteNow != noteWas) 'note': noteNow,
      if (occurredOn != null && _date(occurredOn!) != _date(from.occurredOn))
        'occurredOn': _date(occurredOn!),
      if (!listEquals(fileIds, from.fileIds)) 'fileIds': fileIds,
    };
  }
}

String _two(int n) => n.toString().padLeft(2, '0');

/// `YYYY-MM-DD` of the calendar day in [d] (no time zone shift).
String _date(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}';

/// 409 `balance_not_settled`: a member with an unsettled balance cannot be
/// removed, and a group with one cannot be deleted.
class BalanceNotSettled implements Exception {
  const BalanceNotSettled();

  @override
  String toString() => 'BalanceNotSettled';
}

/// What a new split meets: the form, the 10 second wait, or the daily limit.
enum SplitGateStep { open, wait, limit }

class SplitAllowance {
  const SplitAllowance(this.step, [this.splitsToday]);

  final SplitGateStep step;

  /// Splits already made today (IST); null when not known.
  final int? splitsToday;
}

/// Groups, balances, splits and settlements, all decided by the server.
class SplitsRepository {
  const SplitsRepository(this.api);

  final ApiClient api;

  Future<String> meId() async {
    final json = await api.get('/v1/me') as Map<String, Object?>;
    return json['id']! as String;
  }

  Future<List<Group>> groups() async => [
    for (final g in await api.get('/v1/groups') as List<Object?>)
      Group.fromJson(g! as Map<String, Object?>),
  ];

  /// Creates a group; the Fincy users in [memberUserIds] become invites. A
  /// repeat of [clientId] answers with the group the first try made.
  Future<Group> createGroup(
    String name,
    List<String> memberUserIds, {
    required String clientId,
    String? photoFileId,
  }) async => Group.fromJson(
    await api.post(
          '/v1/groups',
          body: {
            'name': name,
            'memberUserIds': memberUserIds,
            'photoFileId': ?photoFileId,
            'clientId': clientId,
          },
        )
        as Map<String, Object?>,
  );

  Future<GroupDetail> renameGroup(String id, String name) async =>
      GroupDetail.fromJson(
        await api.patch('/v1/groups/$id', body: {'name': name})
            as Map<String, Object?>,
      );

  /// Sets the group photo, or removes it when [fileId] is null.
  Future<GroupDetail> setGroupPhoto(String id, String? fileId) async =>
      GroupDetail.fromJson(
        await api.patch('/v1/groups/$id', body: {'photoFileId': fileId})
            as Map<String, Object?>,
      );

  Future<void> removeMember(String groupId, String userId) =>
      _unsettled(() => api.delete('/v1/groups/$groupId/members/$userId'));

  Future<void> deleteGroup(String id) =>
      _unsettled(() => api.delete('/v1/groups/$id'));

  Future<void> _unsettled(Future<Object?> Function() call) async {
    try {
      await call();
    } on ApiException catch (e) {
      if (e.status == 409 && e.code == 'balance_not_settled') {
        throw const BalanceNotSettled();
      }
      rethrow;
    }
  }

  Future<GroupDetail> group(String id) async => GroupDetail.fromJson(
    await api.get('/v1/groups/$id') as Map<String, Object?>,
  );

  Future<List<Balance>> balances() async => [
    for (final b in await api.get('/v1/balances') as List<Object?>)
      Balance.fromJson(b! as Map<String, Object?>),
  ];

  Future<List<BalanceBreakdown>> breakdown() async => [
    for (final b in await api.get('/v1/balances/breakdown') as List<Object?>)
      BalanceBreakdown.fromJson(b! as Map<String, Object?>),
  ];

  /// A countdown ticket; the server checks its age when the split is saved.
  Future<String> ticket() async {
    final json = await api.post('/v1/splits/ticket') as Map<String, Object?>;
    return json['ticket']! as String;
  }

  /// What a new split will meet today, asked before the form is shown. Only
  /// advice: the server still decides when the split is saved. Throws on any
  /// failure (offline, an older server with no such route).
  Future<SplitAllowance> allowance() async {
    final json = await api.get('/v1/splits/allowance') as Map<String, Object?>;
    return SplitAllowance(switch (json['step']) {
      'wait' => SplitGateStep.wait,
      'limit' => SplitGateStep.limit,
      _ => SplitGateStep.open,
    }, json['splitsToday'] as int?);
  }

  /// [clientId] is the form's id: the same one on every try, so the server
  /// saves the split once (409 `client_id_reused` when the content changed).
  Future<SplitOutcome> createSplit(
    SplitRequest request, {
    String? clientId,
  }) async {
    try {
      final json =
          await api.post(
                '/v1/splits',
                body: {...request.toJson(), 'clientId': ?clientId},
              )
              as Map<String, Object?>;
      return SplitSaved(Expense.fromJson(json));
    } on ApiException catch (e) {
      if (e.status == 409 && e.code == 'countdown_required') {
        return const SplitNeedsCountdown();
      }
      if (e.status == 402 && e.code == 'split_limit') {
        return const SplitLimitReached();
      }
      rethrow;
    }
  }

  Future<Expense> expense(String id) async =>
      Expense.fromJson(await api.get('/v1/splits/$id') as Map<String, Object?>);

  /// Edits the split [from]; the countdown ticket is never sent and only the
  /// fields that changed are. The request's `fileIds` are the photos the split
  /// should have (an empty list removes every photo).
  ///
  /// An edit that changes nothing sends nothing and returns [from]: the server
  /// would otherwise record an edit and tell everyone.
  Future<Expense> updateSplit(Expense from, SplitRequest request) async {
    final patch = request.toPatchJson(from);
    if (patch.isEmpty) return from;
    if (patch.containsKey('fileIds')) {
      // The list replaces the split's photos, which someone else may have
      // changed since the form opened: apply what this user did to them.
      // ponytail: a change between this read and the save is still lost; the
      // server would need add and remove lists to close that.
      final current = (await expense(from.id)).fileIds;
      final removed = from.fileIds.toSet().difference(request.fileIds.toSet());
      patch['fileIds'] = [
        for (final id in current)
          if (!removed.contains(id)) id,
        for (final id in request.fileIds)
          if (!from.fileIds.contains(id) && !current.contains(id)) id,
      ];
    }
    return Expense.fromJson(
      await api.patch('/v1/splits/${from.id}', body: patch)
          as Map<String, Object?>,
    );
  }

  Future<void> deleteSplit(String id) async {
    await api.delete('/v1/splits/$id');
  }

  /// A page of splits of one group or with one person, newest first.
  Future<ExpensePage> expenses({
    String? groupId,
    String? withUserId,
    String? before,
    int limit = 20,
  }) async => ExpensePage.fromJson(
    await api.get(
          Uri(
            path: '/v1/splits',
            queryParameters: {
              'groupId': ?groupId,
              'withUserId': ?withUserId,
              'before': ?before,
              'limit': '$limit',
            },
          ).toString(),
        )
        as Map<String, Object?>,
  );

  /// Owed and lent totals; [month] is the IST month to count.
  Future<BalanceSummary> summary(DateTime month) async {
    final m = '${month.year.toString().padLeft(4, '0')}-${_two(month.month)}';
    return BalanceSummary.fromJson(
      await api.get('/v1/balances/summary?month=$m') as Map<String, Object?>,
    );
  }

  /// Records a settlement; [groupId] (from a group screen) lets the group's
  /// balances net it. [occurredOn] is the day the money changed hands (the
  /// server uses today when null). [clientId] as in [createSplit].
  Future<Settlement> settle({
    required String withUserId,
    required int paise,
    required bool paid,
    String? groupId,
    DateTime? occurredOn,
    String? note,
    String? clientId,
  }) async => Settlement.fromJson(
    await api.post(
          '/v1/settlements',
          body: {
            'withUserId': withUserId,
            'paise': paise,
            'direction': paid ? 'paid' : 'received',
            'groupId': ?groupId,
            'occurredOn': ?occurredOn == null ? null : _isoDay(occurredOn),
            'note': ?note,
            'clientId': ?clientId,
          },
        )
        as Map<String, Object?>,
  );

  /// A page of settle-ups of one group or with one person, newest first.
  Future<SettlementPage> settlements({
    String? groupId,
    String? withUserId,
    String? before,
    int limit = 20,
  }) async => SettlementPage.fromJson(
    await api.get(
          Uri(
            path: '/v1/settlements',
            queryParameters: {
              'groupId': ?groupId,
              'withUserId': ?withUserId,
              'before': ?before,
              'limit': '$limit',
            },
          ).toString(),
        )
        as Map<String, Object?>,
  );

  /// One settle-up, a deleted one too (its `deleted` flag says so). A 404 when
  /// the user can no longer see it.
  Future<Settlement> settlement(String id) async => Settlement.fromJson(
    await api.get('/v1/settlements/$id') as Map<String, Object?>,
  );

  Future<void> deleteSettlement(String id) async {
    await api.delete('/v1/settlements/$id');
  }
}

String _isoDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}';

final splitsRepositoryProvider = Provider<SplitsRepository>((ref) {
  // Signing out drops everything read for that user. Only signed-in or not
  // counts: locking and unlocking the app must not refetch.
  ref.watch(authStateProvider.select((s) => s is SignedOut));
  return SplitsRepository(ref.watch(apiClientProvider));
});

final meIdProvider = FutureProvider<String>(
  (ref) => ref.watch(splitsRepositoryProvider).meId(),
  retry: (_, _) => null,
);

final groupsProvider = FutureProvider<List<Group>>(
  (ref) => ref.watch(splitsRepositoryProvider).groups(),
  retry: (_, _) => null,
);

final balancesProvider = FutureProvider<List<Balance>>(
  (ref) => ref.watch(splitsRepositoryProvider).balances(),
  retry: (_, _) => null,
);

final balanceBreakdownProvider = FutureProvider<List<BalanceBreakdown>>(
  (ref) => ref.watch(splitsRepositoryProvider).breakdown(),
  retry: (_, _) => null,
);

/// The first page of splits with one person (and, when set, in one group).
typedef PersonSplitsKey = ({String userId, String? groupId});

final personSplitsProvider =
    FutureProvider.family<ExpensePage, PersonSplitsKey>(
      (ref, key) => ref
          .watch(splitsRepositoryProvider)
          .expenses(withUserId: key.userId, groupId: key.groupId),
      retry: (_, _) => null,
    );

/// The first page of settle-ups with one person (and, when set, in one group).
final personSettlementsProvider =
    FutureProvider.family<SettlementPage, PersonSplitsKey>(
      (ref, key) => ref
          .watch(splitsRepositoryProvider)
          .settlements(withUserId: key.userId, groupId: key.groupId),
      retry: (_, _) => null,
    );

/// The first page of settle-ups in one group.
final groupSettlementsProvider = FutureProvider.family<SettlementPage, String>(
  (ref, id) => ref.watch(splitsRepositoryProvider).settlements(groupId: id),
  retry: (_, _) => null,
);

final groupDetailProvider = FutureProvider.family<GroupDetail, String>(
  (ref, id) => ref.watch(splitsRepositoryProvider).group(id),
  retry: (_, _) => null,
);

/// The owed and lent totals of one IST month.
final balanceSummaryProvider = FutureProvider.family<BalanceSummary, YearMonth>(
  (ref, month) => ref
      .watch(splitsRepositoryProvider)
      .summary(DateTime(month.year, month.month)),
  retry: (_, _) => null,
);

/// Drops everything read about splits, so it is read again: [invalidate] is
/// `ref.invalidate` of a [Ref] or a [WidgetRef]. The one list behind
/// [refreshSplits] and the foreground push.
void invalidateSplitsData(void Function(ProviderOrFamily provider) invalidate) {
  for (final p in <ProviderOrFamily>[
    groupsProvider,
    balancesProvider,
    balanceBreakdownProvider,
    peopleProvider,
    groupDetailProvider,
    personSplitsProvider,
    personSettlementsProvider,
    groupSettlementsProvider,
    balanceSummaryProvider,
  ]) {
    invalidate(p);
  }
}

/// Reloads everything a saved split or settlement changes.
void refreshSplits(WidgetRef ref) => invalidateSplitsData(ref.invalidate);
