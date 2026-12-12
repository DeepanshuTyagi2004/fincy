import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/api/api_client.dart';
import '../../app/api/api_exception.dart';
import '../../app/api/api_providers.dart';
import '../../app/auth/auth_state.dart';
import 'splits_models.dart';

/// 409 `reinvite_too_soon`: a rejected invite cannot be sent again within a day.
class ReinviteTooSoon implements Exception {
  const ReinviteTooSoon();

  @override
  String toString() => 'ReinviteTooSoon';
}

/// 409 `already_member`: the person is already in the group.
class AlreadyMember implements Exception {
  const AlreadyMember();

  @override
  String toString() => 'AlreadyMember';
}

/// Finding people, invites, connections and push registration.
class PeopleRepository {
  const PeopleRepository(this.api);

  final ApiClient api;

  /// Whether the number belongs to a Fincy user. The server never stores it.
  Future<PersonLookup> lookup(String phone) async => PersonLookup.fromJson(
    await api.post('/v1/people/lookup', body: {'phone': phone})
        as Map<String, Object?>,
  );

  /// Everyone the user can split with: connections, people in a shared group
  /// and people with an open balance. Names and orb colours only.
  Future<List<Member>> people() async => [
    for (final m in await api.get('/v1/people') as List<Object?>)
      Member.fromJson(m! as Map<String, Object?>),
  ];

  Future<Invite> inviteToGroup(String groupId, String userId) => _conflicts(
    () async => Invite.fromJson(
      await api.post(
            '/v1/groups/$groupId/invites/users',
            body: {'userId': userId},
          )
          as Map<String, Object?>,
    ),
  );

  /// Asks to connect: an [Invite], or null when already connected.
  Future<Invite?> requestConnection(String userId) => _conflicts(() async {
    final json =
        await api.post('/v1/connections', body: {'userId': userId})
            as Map<String, Object?>;
    return json['connected'] == true ? null : Invite.fromJson(json);
  });

  Future<InviteInbox> invites() async => InviteInbox.fromJson(
    await api.get('/v1/invites') as Map<String, Object?>,
  );

  Future<Invite> accept(String id) => _answer(id, 'accept');

  Future<Invite> reject(String id) => _answer(id, 'reject');

  Future<Invite> _answer(String id, String verb) async => Invite.fromJson(
    await api.post('/v1/invites/$id/$verb') as Map<String, Object?>,
  );

  Future<void> cancel(String id) async {
    await api.delete('/v1/invites/$id');
  }

  Future<void> registerPushToken(
    String deviceId,
    String token,
    String platform,
  ) async {
    await api.put(
      '/v1/me/push-token',
      body: {'deviceId': deviceId, 'token': token, 'platform': platform},
    );
  }

  Future<void> unregisterPushToken(String deviceId) async {
    await api.delete('/v1/me/push-token', body: {'deviceId': deviceId});
  }

  Future<void> setSplitPush(bool on) async {
    await api.patch('/v1/me', body: {'splitPush': on});
  }

  Future<T> _conflicts<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on ApiException catch (e) {
      if (e.status == 409 && e.code == 'reinvite_too_soon') {
        throw const ReinviteTooSoon();
      }
      if (e.status == 409 && e.code == 'already_member') {
        throw const AlreadyMember();
      }
      rethrow;
    }
  }
}

final peopleRepositoryProvider = Provider<PeopleRepository>((ref) {
  ref.watch(authStateProvider.select((s) => s is SignedOut));
  return PeopleRepository(ref.watch(apiClientProvider));
});

/// The user's incoming and outgoing invites.
final invitesProvider = FutureProvider<InviteInbox>(
  (ref) => ref.watch(peopleRepositoryProvider).invites(),
  retry: (_, _) => null,
);

/// The people the user can split with, from `GET /v1/people`. Unlike the
/// balances it includes a connected person who owes nothing yet.
final peopleProvider = FutureProvider<List<Member>>(
  (ref) => ref.watch(peopleRepositoryProvider).people(),
  retry: (_, _) => null,
);
