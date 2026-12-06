import 'dart:convert';

import 'package:fincy/app/premium/entitlement_token.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/premium_support.dart';

void main() {
  final exp = DateTime.utc(2026, 12, 10);

  test('a signed token for this device verifies', () async {
    final m = await TokenMinter.create();
    final t = await m.mint(deviceId: 'dev1', expiresAt: exp);
    final v = await verifyEntitlementToken(
      t,
      publicKey: m.publicKey,
      deviceId: 'dev1',
    );
    expect(v!.expiresAt, exp);
    expect(v.graceEndsAt, exp.add(const Duration(hours: 72)));
  });

  test('the wrong device, key, alg, exp or shape is refused', () async {
    final m = await TokenMinter.create();
    final other = await TokenMinter.create();
    final good = await m.mint(deviceId: 'dev1', expiresAt: exp);
    Future<VerifiedToken?> check(String t, {List<int>? key}) =>
        verifyEntitlementToken(
          t,
          publicKey: key ?? m.publicKey,
          deviceId: 'dev1',
        );

    expect(await check(await m.mint(deviceId: 'dev2', expiresAt: exp)), isNull);
    expect(await check(good, key: other.publicKey), isNull);
    expect(
      await check(await m.mint(deviceId: 'dev1', expiresAt: exp, alg: 'HS256')),
      isNull,
    );
    expect(
      await check(await m.mint(deviceId: 'dev1', expiresAt: exp, exp: 'soon')),
      isNull,
    );
    // Payload swapped after signing.
    final parts = good.split('.');
    final forged = base64Url
        .encode(utf8.encode('{"dev":"dev1","exp":9999999999}'))
        .replaceAll('=', '');
    expect(await check('${parts[0]}.$forged.${parts[2]}'), isNull);
    expect(await check('only.two'), isNull);
    expect(await check('a.b.c'), isNull);
  });

  test('the placeholder key is 32 bytes and verifies nothing', () async {
    final key = base64Url.decode(base64Url.normalize(entitlementPublicKey));
    expect(key, hasLength(32));
    final m = await TokenMinter.create();
    final t = await m.mint(deviceId: 'dev1', expiresAt: exp);
    expect(
      await verifyEntitlementToken(t, publicKey: key, deviceId: 'dev1'),
      isNull,
    );
  });
}
