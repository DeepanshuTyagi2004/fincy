import 'dart:async';
import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:fincy/app/api/api_providers.dart';
import 'package:fincy/app/api/session_store.dart';
import 'package:fincy/app/premium/entitlement_controller.dart';
import 'package:fincy/app/premium/purchase_controller.dart';
import 'package:fincy/app/premium/store_service.dart';
import 'package:fincy/app/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'fake_api.dart';
import 'memory_key_store.dart';

/// The fixed instant the premium tests run at.
final premiumNow = DateTime.utc(2026, 12, 9, 6);

String _b64(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');

/// Signs tokens like the backend does: Ed25519 over `header.payload`.
class TokenMinter {
  TokenMinter._(this._pair, this.publicKey);

  static Future<TokenMinter> create() async {
    final pair = await Ed25519().newKeyPair();
    final pub = await pair.extractPublicKey();
    return TokenMinter._(pair, pub.bytes);
  }

  final SimpleKeyPair _pair;
  final List<int> publicKey;

  Future<String> mint({
    required String deviceId,
    required DateTime expiresAt,
    String alg = 'EdDSA',
    Object? exp,
    Object? sub = 'uid-1',
    DateTime? issuedAt,
  }) async {
    final header = _b64(utf8.encode(jsonEncode({'alg': alg})));
    final payload = _b64(
      utf8.encode(
        jsonEncode({
          'dev': deviceId,
          'sub': ?sub,
          'iat': ?(issuedAt == null
              ? null
              : issuedAt.millisecondsSinceEpoch ~/ 1000),
          'exp': exp ?? expiresAt.millisecondsSinceEpoch ~/ 1000,
        }),
      ),
    );
    final sig = await Ed25519().sign(
      utf8.encode('$header.$payload'),
      keyPair: _pair,
    );
    return '$header.$payload.${_b64(sig.bytes)}';
  }
}

/// A scripted store.
class FakeStore implements StoreService {
  bool available = true;
  bool productsThrow = false;
  bool buyThrows = false;
  bool restoreThrows = false;
  bool completeThrows = false;
  List<StoreProduct> catalogue = [
    StoreProduct(id: 'premium_yearly', price: '₹749.00'),
    StoreProduct(id: 'premium_monthly', price: '₹95.00'),
  ];
  final bought = <String>[];
  final accounts = <String>[];
  final trials = <bool>[];
  final completed = <StorePurchase>[];
  int restores = 0;

  /// What the store holds unacknowledged.
  List<StorePurchase> waiting = [];
  int queries = 0;
  bool queryThrows = false;

  /// When set, [unacknowledged] and [restore] wait for it.
  Completer<void>? gate;
  final _updates = StreamController<StorePurchase>.broadcast();

  void emit(StorePurchase p) => _updates.add(p);

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<List<StoreProduct>> products(Set<String> ids) async {
    if (productsThrow) throw StateError('store down');
    return catalogue.where((p) => ids.contains(p.id)).toList();
  }

  @override
  Stream<StorePurchase> get purchases => _updates.stream;

  @override
  Future<void> buy(
    String productId, {
    required String accountId,
    bool trial = false,
  }) async {
    if (buyThrows) throw StateError('no');
    bought.add(productId);
    trials.add(trial);
    accounts.add(accountId);
  }

  @override
  Future<void> restore() async {
    if (restoreThrows) throw StateError('no');
    restores++;
    await gate?.future;
  }

  @override
  Future<List<StorePurchase>> unacknowledged() async {
    queries++;
    await gate?.future;
    if (queryThrows) throw StateError('no');
    return waiting;
  }

  @override
  Future<void> complete(StorePurchase purchase) async {
    if (completeThrows) throw StateError('no');
    completed.add(purchase);
  }
}

/// Everything the premium providers need, wired to fakes.
class PremiumRig {
  PremiumRig._(this.api, this.harness, this.keys, this.minter, this.store);

  static Future<PremiumRig> create({
    FakeApi? api,
    http.Client? client,
    MemoryKeyStore? keys,
  }) async {
    final fake = api ?? FakeApi();
    fake.on('GET', '/v1/me', (_) => const FakeReply(200, {'id': 'uid-1'}));
    final k = keys ?? MemoryKeyStore();
    final harness = ApiHarness(
      fake,
      session: oldSession,
      http: client,
      keys: k,
    );
    return PremiumRig._(
      fake,
      harness,
      k,
      await TokenMinter.create(),
      FakeStore(),
    );
  }

  final FakeApi api;
  final ApiHarness harness;
  final MemoryKeyStore keys;
  final TokenMinter minter;
  final FakeStore store;

  /// The same phone (keys, signing key, store) with the network down.
  PremiumRig offline() => PremiumRig._(
    api,
    ApiHarness(
      api,
      session: oldSession,
      http: MockClient((_) async => throw http.ClientException("offline")),
      keys: keys,
    ),
    keys,
    minter,
    store,
  );

  Future<String> deviceId() => DeviceId(keys).get();

  List<Override> overrides({DateTime? now}) => [
    apiClientProvider.overrideWithValue(harness.client),
    keyStoreProvider.overrideWithValue(keys),
    deviceIdProvider.overrideWithValue(DeviceId(keys)),
    entitlementPublicKeyProvider.overrideWithValue(minter.publicKey),
    storeServiceProvider.overrideWithValue(store),
    nowProvider.overrideWithValue(now ?? premiumNow),
  ];

  /// The overrides a screen test adds to `pumpApp` (which sets the key store
  /// and the clock itself).
  List<Override> screenOverrides() => [
    apiClientProvider.overrideWithValue(harness.client),
    deviceIdProvider.overrideWithValue(DeviceId(keys)),
    entitlementPublicKeyProvider.overrideWithValue(minter.publicKey),
    storeServiceProvider.overrideWithValue(store),
  ];

  /// Backend says Premium and hands out [token].
  void serverPremium(String token, {String source = 'store'}) {
    api.on(
      'GET',
      '/v1/entitlements',
      (_) => FakeReply(200, {
        'premium': true,
        'source': source,
        'expiresAt': null,
        'state': 'active',
      }),
    );
    api.on(
      'POST',
      '/v1/entitlements/token',
      (_) => FakeReply(200, {'token': token, 'expiresAt': null}),
    );
  }

  void serverFree() => api.on(
    'GET',
    '/v1/entitlements',
    (_) => const FakeReply(200, {
      'premium': false,
      'source': null,
      'expiresAt': null,
      'state': 'none',
    }),
  );

  ProviderContainer container({DateTime? now}) {
    final c = ProviderContainer(overrides: overrides(now: now));
    return c;
  }
}
