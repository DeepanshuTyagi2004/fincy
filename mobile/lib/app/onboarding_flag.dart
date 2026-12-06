import 'key_store.dart';

const _onboardedKeyName = 'onboarding_done';
const _onboardedValue = [1];

/// Where the first run stopped; `onboarding_flow.dart` reads and writes it.
const onboardingStepKeyName = 'onboarding_step';

/// Whether the first-run flow has been completed. Kept in secure storage next
/// to, but apart from, the database key: a wiped store shows onboarding again,
/// which matches the fresh database that follows. A read that fails counts as
/// not onboarded: showing the welcome again beats a crash at start.
Future<bool> readOnboarded(KeyStore keys) async {
  try {
    return (await keys.read(_onboardedKeyName))?.isNotEmpty ?? false;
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

/// Forgets that the first run is done, and where it stopped: the next sign-in
/// starts it again from the name step. The store cannot delete, so an empty
/// value stands for "not set". A write that fails is dropped.
Future<void> clearOnboarded(KeyStore keys) async {
  try {
    await keys.write(_onboardedKeyName, const []);
    await keys.write(onboardingStepKeyName, const []);
  } on Object {
    // Best effort: the welcome flow may be skipped once for the next user.
  }
}
