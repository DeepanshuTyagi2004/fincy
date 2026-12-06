import '../../features/lock/app_lock.dart';
import '../../features/onboarding/onboarding_flow.dart';
import '../api/session_store.dart';
import '../key_store.dart';
import '../onboarding_flag.dart';
import 'auth_state.dart';

/// Where a run starts, from what is stored: no session is signed out (the
/// local ledger is untouched, and signing in again brings the user back to
/// it); a session without a finished first run resumes at its step; the app
/// lock, when on, covers a finished one. A session that cannot be read counts
/// as none: the user signs in again, nothing is deleted.
Future<AuthState> initialAuthState(KeyStore keys) async {
  Session? session;
  try {
    session = await SessionStore(keys).read();
  } on Object {
    session = null;
  }
  if (session == null) return const SignedOut();
  if (!await readOnboarded(keys)) {
    return Onboarding(await readOnboardingStep(keys));
  }
  return await readAppLock(keys) ? const Locked() : const Ready();
}
