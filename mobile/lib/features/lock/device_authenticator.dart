import 'package:local_auth/local_auth.dart';

import 'app_lock.dart';

/// Biometric with the device PIN, pattern or password as the fallback (the
/// default mode of local_auth, not biometric-only). The maths of what counts
/// as "this phone cannot check" lives here, where it is tested: that result
/// keeps a locked app locked.
class DeviceAuthenticator implements Authenticator {
  DeviceAuthenticator([LocalAuthentication? auth])
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  /// The prompt that is up: a second ask joins it, it never stacks another.
  Future<UnlockResult>? _asking;

  @override
  Future<UnlockResult> authenticate(String reason) =>
      _asking ??= _ask(reason).whenComplete(() => _asking = null);

  Future<UnlockResult> _ask(String reason) async {
    try {
      if (!await _auth.isDeviceSupported()) return UnlockResult.unavailable;
      return await _auth.authenticate(localizedReason: reason)
          ? UnlockResult.success
          : UnlockResult.failed;
    } on LocalAuthException catch (e) {
      return switch (e.code) {
        LocalAuthExceptionCode.noCredentialsSet ||
        LocalAuthExceptionCode.noBiometricHardware ||
        LocalAuthExceptionCode.noBiometricsEnrolled => UnlockResult.unavailable,
        _ => UnlockResult.failed,
      };
    } on Object {
      return UnlockResult.failed;
    }
  }
}
