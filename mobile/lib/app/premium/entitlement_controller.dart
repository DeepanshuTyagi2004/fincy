import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_providers.dart';
import '../auth/entitlement.dart';
import '../providers.dart';
import 'entitlement_token.dart';

const _tokenKey = 'entitlement_token';

/// Bytes of the key that checks tokens. Overridden in tests.
final entitlementPublicKeyProvider = Provider<List<int>>(
  (ref) => base64Url.decode(base64Url.normalize(entitlementPublicKey)),
);

/// The user's plan. Starts Free; [refresh] (app start, resume, after a
/// purchase) asks the backend and keeps a device-checked token in secure
/// storage. Offline, a cached token keeps Premium until 72 h past its expiry
/// (SECURITY.md §5.2), then Free. Nothing here throws or touches the ledger.
class EntitlementController extends Notifier<Entitlement> {
  @override
  Entitlement build() => Entitlement.free;

  /// Never throws: any failure leaves the cached-token rule to decide.
  Future<void> refresh() async {
    final api = ref.read(apiClientProvider);
    try {
      final server = await api.get('/v1/entitlements') as Map<String, Object?>;
      if (server['premium'] != true) {
        await _store('');
        state = Entitlement.free;
        return;
      }
      final fresh = await _fetchToken();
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

  Future<VerifiedToken?> _fetchToken() async {
    final api = ref.read(apiClientProvider);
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
    if (verified == null || !_valid(verified)) return null;
    await _store(token);
    return verified;
  }

  Future<Entitlement> _fromCache() async {
    try {
      final bytes = await ref.read(keyStoreProvider).read(_tokenKey);
      if (bytes == null || bytes.isEmpty) return Entitlement.free;
      final verified = await verifyEntitlementToken(
        utf8.decode(bytes),
        publicKey: ref.read(entitlementPublicKeyProvider),
        deviceId: await ref.read(deviceIdProvider).get(),
      );
      if (verified == null || !_inGrace(verified)) return Entitlement.free;
      return Entitlement(premium: true, expiresAt: verified.expiresAt);
    } on Object {
      return Entitlement.free;
    }
  }

  bool _valid(VerifiedToken t) => ref.read(nowProvider).isBefore(t.expiresAt);

  bool _inGrace(VerifiedToken t) =>
      ref.read(nowProvider).isBefore(t.graceEndsAt);

  Future<void> _store(String token) async {
    try {
      await ref.read(keyStoreProvider).write(_tokenKey, utf8.encode(token));
    } on Object {
      // A failed cache write only costs the offline grace.
    }
  }
}

final entitlementControllerProvider =
    NotifierProvider<EntitlementController, Entitlement>(
      EntitlementController.new,
    );
