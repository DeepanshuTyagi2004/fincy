import 'package:fincy/app/gmail/gmail_client.dart';
import 'package:fincy/app/platform_services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';

/// A Google Sign-In plugin on a phone that was just started: no account is
/// cached, `attemptLightweightAuthentication` finds [device] (on Android it
/// may show a bottom sheet to do so), and Gmail tokens are handed out for the
/// account asked for, or for none.
class _Platform extends GoogleSignInPlatform {
  bool failInit = false;
  int inits = 0;
  int disconnects = 0;
  int authenticates = 0;
  int lightweights = 0;
  int tokenRequests = 0;
  Object? disconnectError;

  /// Whether a token can be had without a screen.
  bool granted = true;
  Object? tokenError;
  AuthorizationRequestDetails? lastRequest;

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
  ) async {
    lightweights++;
    return device == null ? null : _result(device!);
  }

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
    lastRequest = params.request;
    if (tokenError != null) throw tokenError!;
    if (!granted && !params.request.promptIfUnauthorized) return null;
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
    test('asks the account-less client and never shows a screen', () async {
      expect(await authorizer.silentToken(), 'tok-for-null');
      expect(platform.lastRequest!.promptIfUnauthorized, isFalse);
      expect(platform.lastRequest!.scopes, [gmailReadonlyScope]);
      // No account lookup: on Android it can fall back to a bottom sheet.
      expect(platform.lightweights, 0);
      expect(platform.authenticates, 0);
    });

    test('is null when Google needs the user', () async {
      platform.granted = false;
      expect(await authorizer.silentToken(), isNull);
      expect(platform.authenticates, 0);
    });

    test('throws when Google fails, so that is not "no consent"', () async {
      for (final code in [
        GoogleSignInExceptionCode.unknownError,
        GoogleSignInExceptionCode.interrupted,
        GoogleSignInExceptionCode.providerConfigurationError,
      ]) {
        platform.tokenError = GoogleSignInException(code: code);
        await expectLater(
          authorizer.silentToken(),
          throwsA(isA<GoogleSignInException>()),
        );
      }
    });

    test('is null when the user must act', () async {
      for (final code in [
        GoogleSignInExceptionCode.canceled,
        GoogleSignInExceptionCode.userMismatch,
      ]) {
        platform.tokenError = GoogleSignInException(code: code);
        expect(await authorizer.silentToken(), isNull);
      }
    });
  });

  group('revoke from the Unlink screen', () {
    test('rebuilds the account quietly, then disconnects it', () async {
      expect(await authorizer.revoke('ASHA@example.com'), isTrue);
      expect(platform.disconnects, 1);
      expect(platform.authenticates, 0);
    });

    test('shows the picker when no account is found', () async {
      platform.device = null;
      expect(await authorizer.revoke('asha@example.com'), isTrue);
      expect(platform.authenticates, 1);
      expect(platform.disconnects, 1);
    });

    test('is not confirmed when the picker gives another account', () async {
      platform.device = null;
      platform.picked = 'other@example.com';
      expect(await authorizer.revoke('asha@example.com'), isFalse);
      expect(platform.disconnects, 0);
    });

    test('is not confirmed when Google fails', () async {
      platform.disconnectError = StateError('offline');
      expect(await authorizer.revoke('asha@example.com'), isFalse);
    });
  });
}
