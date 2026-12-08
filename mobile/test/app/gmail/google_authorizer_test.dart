import 'package:fincy/app/platform_services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';

/// A Google Sign-In plugin on a phone that was just started: no account is
/// cached, `attemptLightweightAuthentication` finds [device], and Gmail
/// tokens are only handed out for the account asked for.
class _Platform extends GoogleSignInPlatform {
  bool failInit = false;
  int inits = 0;
  int disconnects = 0;
  int authenticates = 0;
  int tokenRequests = 0;
  Object? disconnectError;

  /// What the quiet sign-in finds; null for none.
  String? device = 'asha@example.com';

  /// What the account picker returns.
  String picked = 'asha@example.com';

  GoogleSignInUserData _user(String email) =>
      GoogleSignInUserData(email: email, id: email);

  AuthenticationResults _result(String email) => AuthenticationResults(
    user: _user(email),
    authenticationTokens: const AuthenticationTokenData(idToken: null),
  );

  @override
  Future<void> init(InitParameters params) async {
    inits++;
    if (failInit) throw StateError('init');
  }

  @override
  Future<AuthenticationResults?>? attemptLightweightAuthentication(
    AttemptLightweightAuthenticationParameters params,
  ) async => device == null ? null : _result(device!);

  @override
  bool supportsAuthenticate() => true;

  @override
  Future<AuthenticationResults> authenticate(
    AuthenticateParameters params,
  ) async {
    authenticates++;
    return _result(picked);
  }

  @override
  bool authorizationRequiresUserInteraction() => false;

  @override
  Future<ClientAuthorizationTokenData?> clientAuthorizationTokensForScopes(
    ClientAuthorizationTokensForScopesParameters params,
  ) async {
    tokenRequests++;
    return ClientAuthorizationTokenData(
      accessToken: 'tok-for-${params.request.email}',
    );
  }

  @override
  Future<ServerAuthorizationTokenData?> serverAuthorizationTokensForScopes(
    ServerAuthorizationTokensForScopesParameters params,
  ) async => null;

  @override
  Future<void> signOut(SignOutParams params) async {}

  @override
  Future<void> disconnect(DisconnectParams params) async {
    disconnects++;
    if (disconnectError != null) throw disconnectError!;
  }
}

void main() {
  late _Platform platform;
  const authorizer = GoogleGmailAuthorizer();

  setUp(() {
    platform = _Platform();
    GoogleSignInPlatform.instance = platform;
  });

  // First: later tests rely on the plugin being started by now.
  test('a failed initialize is retried by the next call', () async {
    platform.failInit = true;
    await expectLater(ensureGoogleSignIn(), throwsStateError);
    platform.failInit = false;
    await ensureGoogleSignIn();
    await ensureGoogleSignIn();
    expect(platform.inits, 2);
  });

  group('silentToken', () {
    test(
      'is the linked account\'s own token, address matched loosely',
      () async {
        platform.device = 'ASHA@Example.com';
        final grant = await authorizer.silentToken('asha@example.com');
        expect(grant!.accessToken, 'tok-for-ASHA@Example.com');
        expect(grant.email.toLowerCase(), 'asha@example.com');
      },
    );

    test('is null for a phone signed in as someone else', () async {
      platform.device = 'other@example.com';
      expect(await authorizer.silentToken('asha@example.com'), isNull);
      expect(platform.tokenRequests, 0);
    });

    test('is null when no account is signed in', () async {
      platform.device = null;
      expect(await authorizer.silentToken('asha@example.com'), isNull);
    });
  });

  group('revoke after an app restart', () {
    test('rebuilds the account, then disconnects it', () async {
      expect(
        await authorizer.revoke('asha@example.com', interactive: false),
        isTrue,
      );
      expect(platform.disconnects, 1);
      expect(platform.authenticates, 0);
    });

    test('cannot confirm without an account and no screen', () async {
      platform.device = null;
      expect(
        await authorizer.revoke('asha@example.com', interactive: false),
        isFalse,
      );
      expect(platform.disconnects, 0);
      expect(platform.authenticates, 0);
    });

    test('shows the picker on the Unlink screen', () async {
      platform.device = null;
      expect(
        await authorizer.revoke('asha@example.com', interactive: true),
        isTrue,
      );
      expect(platform.authenticates, 1);
      expect(platform.disconnects, 1);
    });

    test('is not confirmed when the picker gives another account', () async {
      platform.device = null;
      platform.picked = 'other@example.com';
      expect(
        await authorizer.revoke('asha@example.com', interactive: true),
        isFalse,
      );
      expect(platform.disconnects, 0);
    });

    test('is not confirmed when Google fails', () async {
      platform.disconnectError = StateError('offline');
      expect(
        await authorizer.revoke('asha@example.com', interactive: false),
        isFalse,
      );
    });
  });
}
