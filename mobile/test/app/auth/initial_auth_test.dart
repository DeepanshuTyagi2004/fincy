
import 'package:fincy/app/api/session_store.dart';
import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/auth/initial_auth.dart';
import 'package:fincy/app/local_data.dart';
import 'package:fincy/app/onboarding_flag.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/memory_key_store.dart';

class _OwnerUnreadable extends MemoryKeyStore {
  @override
  Future<List<int>?> read(String name) => name == dataOwnerKeyName
      ? throw StateError('keystore')
      : super.read(name);
}

/// What a start finds: a finished first run, [userId]'s session and [owner]'s
/// data.
Future<AuthState> _start({
  String? userId,
  String? owner,
  String? accessToken,
  MemoryKeyStore? keys,
}) async {
  keys ??= MemoryKeyStore();
  await markOnboarded(keys);
  await SessionStore(keys).write(
    Session(
      accessToken: accessToken ?? accessTokenFor(userId!),
      refreshToken: 'r',
    ),
  );
  if (owner != null) keys.values[dataOwnerKeyName] = owner.codeUnits;
  return initialAuthState(keys);
}

void main() {
  test("the owner's session enters", () async {
    expect(await _start(userId: 'uA', owner: 'uA'), isA<Ready>());
  });

  test("another user's session does not enter (killed mid-switch)", () async {
    expect(await _start(userId: 'uB', owner: 'uA'), isA<SignedOut>());
  });

  test('no stored owner (an update) keeps the user in', () async {
    expect(await _start(userId: 'uA'), isA<Ready>());
  });

  test('an unreadable owner does not enter', () async {
    expect(
      await _start(userId: 'uA', keys: _OwnerUnreadable()),
      isA<SignedOut>(),
    );
  });

  test('a token that names no user does not open owned data', () async {
    expect(await _start(accessToken: 'opaque', owner: 'uA'), isA<SignedOut>());
  });
}
