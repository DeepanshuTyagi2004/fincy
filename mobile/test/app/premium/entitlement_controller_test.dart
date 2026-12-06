import 'dart:convert';

import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/premium/entitlement_controller.dart';
import 'package:fincy/app/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/fake_api.dart';
import '../../support/memory_key_store.dart';
import '../../support/premium_support.dart';

const _hour = Duration(hours: 1);

class _ThrowingKeys extends MemoryKeyStore {
  _ThrowingKeys({this.failRead = false, this.failWrite = false});
  final bool failRead;
  final bool failWrite;

  @override
  Future<List<int>?> read(String name) =>
      failRead && name == 'entitlement_token'
      ? throw StateError('read')
      : super.read(name);

  @override
  Future<void> write(String name, List<int> value) =>
      failWrite && name == 'entitlement_token'
      ? throw StateError('write')
      : super.write(name, value);
}

Future<Entitlement> _refresh(ProviderContainer c) async {
  await c.read(entitlementControllerProvider.notifier).refresh();
  return c.read(entitlementProvider);
}

void main() {
  test('starts Free', () async {
    final rig = await PremiumRig.create();
    final c = rig.container();
    addTearDown(c.dispose);
    expect(c.read(entitlementProvider).premium, isFalse);
  });

  test('server Premium plus a checked token is Premium and cached', () async {
    final rig = await PremiumRig.create();
    final dev = await rig.deviceId();
    final exp = premiumNow.add(const Duration(hours: 24));
    rig.serverPremium(
      await rig.minter.mint(deviceId: dev, expiresAt: exp),
      source: 'referral',
    );
    final c = rig.container();
    addTearDown(c.dispose);

    final e = await _refresh(c);
    expect(e.premium, isTrue);
    expect(e.source, 'referral');
    expect(e.expiresAt, exp);
    expect(rig.api.requests.last.body, {'deviceId': dev});
    expect(rig.keys.values['entitlement_token'], isNotEmpty);
  });

  test('server Free clears the cached token', () async {
    final rig = await PremiumRig.create();
    rig.keys.values['entitlement_token'] = utf8.encode('stale');
    rig.serverFree();
    final c = rig.container();
    addTearDown(c.dispose);
    expect((await _refresh(c)).premium, isFalse);
    expect(rig.keys.values['entitlement_token'], isEmpty);
  });

  group('offline', () {
    Future<(PremiumRig, String)> offline({
      required Duration expiredAgo,
      MemoryKeyStore? keys,
    }) async {
      final client = MockClient((_) async => throw http.ClientException('x'));
      final rig = await PremiumRig.create(client: client, keys: keys);
      final dev = await rig.deviceId();
      final token = await rig.minter.mint(
        deviceId: dev,
        expiresAt: premiumNow.subtract(expiredAgo),
      );
      rig.keys.values['entitlement_token'] = utf8.encode(token);
      return (rig, token);
    }

    test('a token not yet expired keeps Premium', () async {
      final (rig, _) = await offline(expiredAgo: -_hour);
      final c = rig.container();
      addTearDown(c.dispose);
      expect((await _refresh(c)).premium, isTrue);
    });

    test('an expired token is still Premium inside the 72 h grace', () async {
      final (rig, _) = await offline(expiredAgo: const Duration(hours: 71));
      final c = rig.container();
      addTearDown(c.dispose);
      final e = await _refresh(c);
      expect(e.premium, isTrue);
    });

    test('an expired token past the grace is Free, no crash', () async {
      final (rig, _) = await offline(expiredAgo: const Duration(hours: 73));
      final c = rig.container();
      addTearDown(c.dispose);
      expect((await _refresh(c)).premium, isFalse);
    });

    test('no cached token, an empty one or a forged one is Free', () async {
      final (rig, _) = await offline(expiredAgo: _hour);
      final c = rig.container();
      addTearDown(c.dispose);
      rig.keys.values.remove('entitlement_token');
      expect((await _refresh(c)).premium, isFalse);
      rig.keys.values['entitlement_token'] = const [];
      expect((await _refresh(c)).premium, isFalse);
      rig.keys.values['entitlement_token'] = utf8.encode('a.b.c');
      expect((await _refresh(c)).premium, isFalse);
    });

    test('a token for another device is Free', () async {
      final client = MockClient((_) async => throw http.ClientException('x'));
      final rig = await PremiumRig.create(client: client);
      await rig.deviceId();
      rig.keys.values['entitlement_token'] = utf8.encode(
        await rig.minter.mint(
          deviceId: 'someone-else',
          expiresAt: premiumNow.add(_hour),
        ),
      );
      final c = rig.container();
      addTearDown(c.dispose);
      expect((await _refresh(c)).premium, isFalse);
    });

    test('an unreadable key store is Free, not an error', () async {
      final client = MockClient((_) async => throw http.ClientException('x'));
      final rig = await PremiumRig.create(
        client: client,
        keys: _ThrowingKeys(failRead: true),
      );
      final c = rig.container();
      addTearDown(c.dispose);
      expect((await _refresh(c)).premium, isFalse);
    });
  });

  test('a server error falls back to the cached token', () async {
    final rig = await PremiumRig.create();
    final dev = await rig.deviceId();
    rig.keys.values['entitlement_token'] = utf8.encode(
      await rig.minter.mint(deviceId: dev, expiresAt: premiumNow.add(_hour)),
    );
    rig.api.on(
      'GET',
      '/v1/entitlements',
      (_) => const FakeReply(500, {'error': 'x'}),
    );
    final c = rig.container();
    addTearDown(c.dispose);
    expect((await _refresh(c)).premium, isTrue);
  });

  test('a token with a bad signature is refused, so Free', () async {
    final rig = await PremiumRig.create();
    final dev = await rig.deviceId();
    final stranger = await TokenMinter.create();
    rig.serverPremium(
      await stranger.mint(
        deviceId: dev,
        expiresAt: premiumNow.add(const Duration(hours: 24)),
      ),
    );
    final c = rig.container();
    addTearDown(c.dispose);
    expect((await _refresh(c)).premium, isFalse);
  });

  test('a token that is already expired is not accepted fresh', () async {
    final rig = await PremiumRig.create();
    final dev = await rig.deviceId();
    rig.serverPremium(
      await rig.minter.mint(
        deviceId: dev,
        expiresAt: premiumNow.subtract(_hour),
      ),
    );
    final c = rig.container();
    addTearDown(c.dispose);
    expect((await _refresh(c)).premium, isFalse);
  });

  test('a failed cache write still leaves Premium on', () async {
    final rig = await PremiumRig.create(keys: _ThrowingKeys(failWrite: true));
    final dev = await rig.deviceId();
    rig.serverPremium(
      await rig.minter.mint(
        deviceId: dev,
        expiresAt: premiumNow.add(const Duration(hours: 24)),
      ),
    );
    final c = rig.container();
    addTearDown(c.dispose);
    expect((await _refresh(c)).premium, isTrue);
  });

  test('the public key provider reads the build-time placeholder', () {
    final c = ProviderContainer(
      overrides: [nowProvider.overrideWithValue(premiumNow)],
    );
    addTearDown(c.dispose);
    expect(c.read(entitlementPublicKeyProvider), hasLength(32));
  });
}
