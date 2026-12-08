import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import '../api/api_providers.dart';
import '../auth/auth_state.dart';
import '../auth/entitlement.dart';
import '../providers.dart';
import 'entitlement_token.dart';

const _tokenKey = 'entitlement_token';
const _userKey = 'entitlement_user';
const _highWaterKey = 'entitlement_seen';

/// Bytes of the key that checks tokens. Overridden in tests.
final entitlementPublicKeyProvider = Provider<List<int>>(
  (ref) => base64Url.decode(base64Url.normalize(entitlementPublicKey)),
);

/// The user's plan. Starts Free; [refresh] (app start, resume, sign-in, after
/// a purchase) asks the backend and keeps a device-checked token in secure
/// storage. Offline, a cached token keeps Premium until 72 h past its expiry
/// (SECURITY.md §5.2), then Free. The grace clock is the later of the device
/// clock and the latest time the backend ever stamped (token `iat`), stored
/// only from server times, so setting the phone clock back does not extend
/// the grace and a wrong forward jump of the clock never sticks. The cached
/// token counts only for the user `/v1/me` last named; signing out clears it
/// and returns to Free. Nothing here throws or touches the ledger.
class EntitlementController extends Notifier<Entitlement> {
  /// Bumped by [clear]: a refresh that started earlier must not set Premium
  /// for the user who just signed out.
  int _epoch = 0;

  @override
  Entitlement build() {
    ref.listen(authStateProvider, (_, next) {
      if (next is SignedOut) unawaited(clear());
    });
    return Entitlement.free;
  }

  /// Forgets the cached token and its owner; back to Free at once, even if
  /// the wipe fails (storage trouble). The lifecycle calls this again at each
  /// start while signed out, so a failed wipe is retried.
  Future<void> clear() async {
    _epoch++;
    // Already Free: nothing to notify (and this may run during a build).
    if (state.premium) state = Entitlement.free;
    await _store(_tokenKey, '');
    await _store(_userKey, '');
  }

  /// Never throws: any failure leaves the cached-token rule to decide. The
  /// cached token counts first, before any network call, so a paying user is
  /// not shown Free while a slow request is pending.
  Future<void> refresh() async {
    final epoch = _epoch;
    final first = await _fromCache();
    if (epoch == _epoch && first.premium && !state.premium) state = first;
    try {
      final api = ref.read(apiClientProvider);
      final me = (await api.get('/v1/me') as Map<String, Object?>)['id'];
      // Signed out meanwhile: no one owns the cache any more.
      if (epoch != _epoch) return;
      // Whoever is signed in now owns the cache from here on.
      await _store(_userKey, '$me');
      final server = await api.get('/v1/entitlements') as Map<String, Object?>;
      if (epoch != _epoch) return;
      if (server['premium'] != true) {
        await _store(_tokenKey, '');
        state = Entitlement.free;
        return;
      }
      final fresh = await _fetchToken(api, me);
      if (epoch != _epoch) return;
      if (fresh != null) {
        state = Entitlement(
          premium: true,
          expiresAt: fresh.expiresAt,
          source: server['source'] as String?,
        );
        return;
      }
    } on Object {
      // Offline, a server error or a malformed answer: fall to the cache.
    }
    final cached = await _fromCache();
    if (epoch == _epoch) state = cached;
  }

  Future<VerifiedToken?> _fetchToken(ApiClient api, Object? me) async {
    final deviceId = await ref.read(deviceIdProvider).get();
    final reply =
        await api.post('/v1/entitlements/token', body: {'deviceId': deviceId})
            as Map<String, Object?>;
    final token = reply['token'] as String;
    final verified = await verifyEntitlementToken(
      token,
      publicKey: ref.read(entitlementPublicKeyProvider),
      deviceId: deviceId,
    );
    if (verified == null || verified.subject != me) return null;
    // The backend's own clock judges a token it just issued; the phone's may
    // be wrong.
    final DateTime reference = verified.issuedAt ?? ref.read(nowProvider);
    if (!reference.isBefore(verified.expiresAt)) return null;
    await _raiseMark(verified.issuedAt);
    await _store(_tokenKey, token);
    return verified;
  }

  Future<Entitlement> _fromCache() async {
    try {
      final keys = ref.read(keyStoreProvider);
      final bytes = await keys.read(_tokenKey);
      if (bytes == null || bytes.isEmpty) return Entitlement.free;
      final verified = await verifyEntitlementToken(
        utf8.decode(bytes),
        publicKey: ref.read(entitlementPublicKeyProvider),
        deviceId: await ref.read(deviceIdProvider).get(),
      );
      final owner = await keys.read(_userKey);
      if (verified == null ||
          owner == null ||
          utf8.decode(owner) != verified.subject) {
        return Entitlement.free;
      }
      final seen = await _seen();
      if (!seen.isBefore(verified.graceEndsAt)) {
        return Entitlement.unconfirmedFree;
      }
      return Entitlement(premium: true, expiresAt: verified.expiresAt);
    } on Object {
      return Entitlement.free;
    }
  }

  Future<DateTime?> _storedMark() async {
    try {
      final bytes = await ref.read(keyStoreProvider).read(_highWaterKey);
      final stored = bytes == null || bytes.isEmpty
          ? null
          : int.tryParse(utf8.decode(bytes));
      return stored == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(stored, isUtc: true);
    } on Object {
      return null;
    }
  }

  /// The later of the device clock and the stored server-time mark.
  Future<DateTime> _seen() async {
    final now = ref.read(nowProvider);
    final mark = await _storedMark();
    return mark != null && mark.isAfter(now) ? mark : now;
  }

  /// Stores [serverTime] when it is later than the mark. Only backend times
  /// go in, never the device clock.
  Future<void> _raiseMark(DateTime? serverTime) async {
    if (serverTime == null) return;
    final mark = await _storedMark();
    if (mark != null && !serverTime.isAfter(mark)) return;
    await _store(_highWaterKey, '${serverTime.millisecondsSinceEpoch}');
  }

  Future<void> _store(String key, String value) async {
    try {
      await ref.read(keyStoreProvider).write(key, utf8.encode(value));
    } on Object {
      // A failed write only costs the offline grace.
    }
  }
}

final entitlementControllerProvider =
    NotifierProvider<EntitlementController, Entitlement>(
      EntitlementController.new,
    );
