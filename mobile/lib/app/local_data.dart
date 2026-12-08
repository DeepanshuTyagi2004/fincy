import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/splits/pending_people.dart';
import 'gmail/gmail_link.dart';
import 'gmail/gmail_sync.dart';
import 'import_controller.dart';
import 'key_store.dart';
import 'onboarding_flag.dart';
import 'premium/entitlement_controller.dart';
import 'providers.dart';

/// Secure-storage name of the id of the user whose data is on this phone.
const dataOwnerKeyName = 'data_owner';

/// Thrown when the phone's data could not be erased.
class LocalWipeFailed implements Exception {
  const LocalWipeFailed();
}

/// Erases what this phone keeps for the signed-in user: the ledger, budgets
/// and rules (the engine), pending split people, the entitlement cache, the
/// first-run flag and the Gmail link. A running import is stopped first, or
/// it would insert again after the wipe. Throws [LocalWipeFailed] when the
/// engine fails.
Future<void> wipeLocalData(Ref ref) async {
  await ref.read(importControllerProvider.notifier).stop();
  // A Gmail run would ingest into the ledger after the wipe.
  await ref.read(gmailSyncProvider).cancel();
  try {
    await ref.read(engineProvider).wipe();
  } on Object {
    throw const LocalWipeFailed();
  }
  final keys = ref.read(keyStoreProvider);
  await wipePendingPeople(keys);
  await ref.read(entitlementControllerProvider.notifier).clear();
  await clearOnboarded(keys);
  await _wipeLegacyPendingSettle(keys);
  await _unlinkGmail(ref);
  await _clearNotificationQueue(ref);
}

/// How long a wipe waits for Google or the host before moving on.
final wipeStepTimeoutProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 5),
);

/// The ledger is gone: end the Gmail link too (no-op when not linked). Best
/// effort, non-interactive and time-boxed: a revoke that Google cannot answer
/// must not hold up or fail sign-out or account deletion. The phone is
/// unlinked either way; the unconfirmed revoke is left to the user's Google
/// account page.
Future<void> _unlinkGmail(Ref ref) async {
  try {
    await ref
        .read(gmailLinkProvider)
        .unlink(removeEmailOnly: false)
        .timeout(ref.read(wipeStepTimeoutProvider));
  } on Object {
    // Timeout or error: carry on.
  }
}

/// Best effort: the queue holds payment-app text, so it is emptied with the
/// rest, but a host that cannot answer must not fail the wipe.
Future<void> _clearNotificationQueue(Ref ref) async {
  try {
    await ref
        .read(hostApiProvider)
        .clearNotifications()
        .timeout(ref.read(wipeStepTimeoutProvider));
  } on Object {
    // The next sync with access off clears it again.
  }
}

/// Older builds kept a person's name and amount under `pending_settle` for
/// the UPI settle flow removed in #93. Nothing reads it now, so wipe it.
/// Best effort: the store cannot delete a key, so it is emptied.
Future<void> _wipeLegacyPendingSettle(KeyStore keys) async {
  try {
    await keys.write('pending_settle', const []);
  } on Object {
    // Nothing more can be done; nothing reads the key.
  }
}

/// Whose data is on this phone; null when no one's (a fresh install). Throws
/// when the key store cannot be read: that is not "no owner", and the caller
/// must neither wipe nor enter the app on it.
Future<String?> readDataOwner(Ref ref) async {
  final bytes = await ref.read(keyStoreProvider).read(dataOwnerKeyName);
  if (bytes == null || bytes.isEmpty) return null;
  return String.fromCharCodes(bytes);
}

/// Records [userId] as the owner of the data on this phone. Best effort.
Future<void> writeDataOwner(Ref ref, String userId) async {
  try {
    await ref.read(keyStoreProvider).write(dataOwnerKeyName, userId.codeUnits);
  } on Object {
    // A failed write only means the next sign-in sees no owner.
  }
}
