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
/// (SECURITY.md §5.2), then Free. The clock used is the later of the device
/// clock and the latest time ever seen (device or backend `iat`), so setting
/// the phone clock back does not extend the grace. Signing out clears the
/// token and returns to Free. Nothing here throws or touches the ledger.
class EntitlementController extends Notifier<Entitlement> {
  @override
  Entitlement build() {
    ref.listen(authStateProvider, (_, next) {
      if (next is SignedOut) clear();
    });
    return Entitlement.free;
  }

  /// Forgets the cached token and its owner; back to Free.
  Future<void> clear() async {
    state = Entitlement.free;
    await _store(_tokenKey, '');
    await _store(_userKey, '');
  }

  /// Never throws: any failure leaves the cached-token rule to decide.
  Future<void> refresh() async {
    try {
      await _seen(null);
      final api = ref.read(apiClientProvider);
      final server = await api.get('/v1/entitlements') as Map<String, Object?>;
      if (server['premium'] != true) {
        await _store(_tokenKey, '');
        state = Entitlement.free;
        return;
      }
      final fresh = await _fetchToken(api);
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
    state = await _fromCache();
  }

  Future<VerifiedToken?> _fetchToken(ApiClient api) async {
    final deviceId = await ref.read(deviceIdProvider).get();
    final me = await api.get('/v1/me') as Map<String, Object?>;
    final reply =
        await api.post('/v1/entitlements/token', body: {'deviceId': deviceId})
            as Map<String, Object?>;
    final token = reply['token'] as String;
    final verified = await verifyEntitlementToken(
      token,
      publicKey: ref.read(entitlementPublicKeyProvider),
      deviceId: deviceId,
    );
    if (verified == null || verified.subject != me['id']) return null;
    final seen = await _seen(verified.issuedAt);
    if (!seen.isBefore(verified.expiresAt)) return null;
    await _store(_tokenKey, token);
    await _store(_userKey, verified.subject);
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
      final seen = await _seen(null);
      if (!seen.isBefore(verified.graceEndsAt)) return Entitlement.free;
      return Entitlement(premium: true, expiresAt: verified.expiresAt);
    } on Object {
      return Entitlement.free;
    }
  }

  /// The latest instant ever seen: the device clock now, a time the backend
  /// stamped ([serverTime]) and the stored high-water mark. Persisted, so a
  /// clock set back later cannot move it back.
  Future<DateTime> _seen(DateTime? serverTime) async {
    var seen = ref.read(nowProvider);
    if (serverTime != null && serverTime.isAfter(seen)) seen = serverTime;
    try {
      final bytes = await ref.read(keyStoreProvider).read(_highWaterKey);
      final stored = bytes == null || bytes.isEmpty
          ? null
          : int.tryParse(utf8.decode(bytes));
      if (stored != null) {
        final past = DateTime.fromMillisecondsSinceEpoch(stored, isUtc: true);
        if (past.isAfter(seen)) seen = past;
      }
    } on Object {
      // An unreadable mark leaves the device clock to decide.
    }
    await _store(_highWaterKey, '${seen.millisecondsSinceEpoch}');
    return seen;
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
