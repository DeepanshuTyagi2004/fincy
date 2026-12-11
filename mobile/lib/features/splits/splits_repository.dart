import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/api/api_client.dart';
import '../../app/api/api_exception.dart';
import '../../app/api/api_providers.dart';
import '../../app/auth/auth_state.dart';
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
  });

  final String? groupId;
  final int paise;
  final String? note;
  final String payerUserId;
  final List<Share> shares;
  final String? ticket;

  /// The same request with the [ticket] from a finished countdown.
  SplitRequest withTicket(String ticket) => SplitRequest(
    groupId: groupId,
    paise: paise,
    note: note,
    payerUserId: payerUserId,
    shares: shares,
    ticket: ticket,
  );

  Map<String, Object?> toJson() => {
    'groupId': ?groupId,
    'paise': paise,
    if (note != null && note!.isNotEmpty) 'note': note,
    'payerUserId': payerUserId,
    'shares': [
      for (final s in shares) {'userId': s.userId, 'paise': s.paise},
    ],
    if (ticket != null) ...{'ticket': ticket, 'waited': true},
  };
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

  /// Creates a group of the user and the Fincy users in [memberUserIds].
  Future<Group> createGroup(String name, List<String> memberUserIds) async =>
      Group.fromJson(
        await api.post(
              '/v1/groups',
              body: {'name': name, 'memberUserIds': memberUserIds},
            )
            as Map<String, Object?>,
      );

  Future<GroupDetail> group(String id) async => GroupDetail.fromJson(
    await api.get('/v1/groups/$id') as Map<String, Object?>,
  );

  Future<List<Balance>> balances() async => [
    for (final b in await api.get('/v1/balances') as List<Object?>)
      Balance.fromJson(b! as Map<String, Object?>),
  ];

  /// A countdown ticket; the server checks its age when the split is saved.
  Future<String> ticket() async {
    final json = await api.post('/v1/splits/ticket') as Map<String, Object?>;
    return json['ticket']! as String;
  }

  Future<SplitOutcome> createSplit(SplitRequest request) async {
    try {
      await api.post('/v1/splits', body: request.toJson());
      return const SplitSaved();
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

  /// Records a settlement; [groupId] (from a group screen) lets the group's
  /// balances net it.
  Future<void> settle({
    required String withUserId,
    required int paise,
    required bool paid,
    String? groupId,
  }) async {
    await api.post(
      '/v1/settlements',
      body: {
        'withUserId': withUserId,
        'paise': paise,
        'direction': paid ? 'paid' : 'received',
        'groupId': ?groupId,
      },
    );
  }
}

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

final groupDetailProvider = FutureProvider.family<GroupDetail, String>(
  (ref, id) => ref.watch(splitsRepositoryProvider).group(id),
  retry: (_, _) => null,
);

/// Reloads everything a saved split or settlement changes.
void refreshSplits(WidgetRef ref) {
  ref
    ..invalidate(groupsProvider)
    ..invalidate(balancesProvider)
    ..invalidate(groupDetailProvider);
}
