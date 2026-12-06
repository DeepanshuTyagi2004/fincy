import 'key_store.dart';

const _onboardedKeyName = 'onboarding_done';
const _onboardedValue = [1];

/// Whether the first-run flow has been completed. Kept in secure storage next
/// to, but apart from, the database key: a wiped store shows onboarding again,
/// which matches the fresh database that follows. A read that fails counts as
/// not onboarded: showing the welcome again beats a crash at start.
Future<bool> readOnboarded(KeyStore keys) async {
  try {
    return (await keys.read(_onboardedKeyName)) != null;
  } on Object {
    return false;
  }
}

/// Records that the first-run flow is done. A write that fails is dropped:
/// the user moves on, and the welcome shows once more at the next start.
Future<void> markOnboarded(KeyStore keys) async {
  try {
    await keys.write(_onboardedKeyName, _onboardedValue);
  } on Object {
    // Best effort; see above.
  }
}
