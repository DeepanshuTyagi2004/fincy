import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/alerts/alerts_providers.dart';
import '../features/alerts/notification_nudge.dart';
import '../features/sorting/dismissed_today.dart';
import '../features/alerts/receive_sms.dart';
import '../features/inbox/inbox_store.dart';
import '../features/splits/pending_people.dart';
import '../features/splits/save_tries.dart';
import '../features/splits/split_snapshot.dart';
import '../features/transaction/original_sms.dart';
import 'gmail/gmail_link.dart';
import 'dealt.dart';
import 'import_controller.dart';
import 'key_store.dart';
import 'ledger_writes.dart';
import 'onboarding_flag.dart';
import 'premium/entitlement_controller.dart';
import 'providers.dart';
import 'user_name.dart';

/// Secure-storage name of the id of the user whose data is on this phone.
const dataOwnerKeyName = 'data_owner';

/// Thrown when the phone's data could not be erased.
class LocalWipeFailed implements Exception {
  const LocalWipeFailed();
}

/// Erases what this phone keeps for the signed-in user: the ledger, budgets
/// and rules (the engine), pending split people, the entitlement cache, the
/// first-run flag, the Gmail link, the notification queue and the payment
/// alerts (switched off and cancelled, their flags cleared). A running
/// import is stopped first, or it would insert again after the wipe; reads in
/// other engines are told to stop writing ([blockLedgerWrites]), and the
/// ingest lease is held across the wipe when it can be had. Throws
/// [LocalWipeFailed] when the engine fails.
Future<void> wipeLocalData(Ref ref) async {
  final keys = ref.read(keyStoreProvider);
  // Before the lease wait: a read holding it stops at its next write.
  await blockLedgerWrites(keys);
  await _stopAlerts(ref);
  await ref.read(importControllerProvider.notifier).stop();
  final leased = await _acquireLease(ref);
  try {
    await _wipe(ref);
  } on LocalWipeFailed {
    // Nothing was erased and the user stays signed in: keep reading.
    try {
      await allowLedgerWrites(keys);
    } on Object {
      // The next start or sign-in turns the reads back on.
    }
    rethrow;
  } finally {
    if (leased) await _releaseLease(ref);
  }
}

/// Best effort: a host that cannot answer must not fail the wipe.
Future<bool> _acquireLease(Ref ref) async {
  try {
    return await ref
        .read(hostApiProvider)
        .acquireIngestLease(ref.read(wipeStepTimeoutProvider).inMilliseconds);
  } on Object {
    return false;
  }
}

Future<void> _releaseLease(Ref ref) async {
  try {
    await ref.read(hostApiProvider).releaseIngestLease();
  } on Object {
    // The lease is released when the engine goes.
  }
}

/// Switches the payment alerts off natively, cancels every posted one and
/// forgets the flags, so a background read cannot post the wiped account's
/// payments. Best effort: the engine wipe below clears the ledger anyway.
Future<void> _stopAlerts(Ref ref) async {
  try {
    await ref.read(paymentAlertsEnabledProvider.notifier).set(false);
    await ref.read(hostApiProvider).setGmailBackground(false);
    final keys = ref.read(keyStoreProvider);
    // The store cannot delete a key; empty counts as never chosen.
    await keys.write(paymentAlertsKey, const []);
    await keys.write(receiveSmsAskedKey, const []);
    ref.invalidate(paymentAlertsEnabledProvider);
  } on Object {
    // Never logged: nothing here carries text.
  }
  // Last, once the notifications are cancelled: a Yes tap before that would
  // otherwise stay queued for the new ledger, whose ids start again.
  await _dropAlertAccepts(ref);
}

/// Empties the native queue of Yes taps: they belong to the wiped account.
Future<void> _dropAlertAccepts(Ref ref) async {
  try {
    final host = ref.read(hostApiProvider);
    await host.ackAlertAccepts(await host.pendingAlertAccepts());
  } on Object {
    // Best effort, and the rest of the stop must still run.
  }
}

Future<void> _wipe(Ref ref) async {
  // Gmail and the notification queue end before the ledger is wiped: a
  // resume in between would read them into the fresh database.
  final gmail = await _detachGmail(ref);
  await _clearNotificationQueue(ref);
  try {
    await ref.read(engineProvider).wipe();
  } on Object {
    throw const LocalWipeFailed();
  }
  // Both live in memory only and outlast the ledger. The next ledger's ids
  // start again, so a cached message lookup would answer for the wrong row.
  ref
    ..invalidate(inboxProvider)
    ..invalidate(sourceSmsProvider);
  final keys = ref.read(keyStoreProvider);
  await wipePendingPeople(keys);
  await wipeSplitSnapshots(keys);
  // The store cannot delete a key; empty is no unanswered try.
  await keys.write(saveTriesKey, const []);
  await keys.write(dealtKey, const []);
  ref.invalidate(dealDeckProvider);
  await ref.read(entitlementControllerProvider.notifier).clear();
  await clearOnboarded(keys);
  // The next account to sign in on this phone starts with the nudge showing.
  await keys.write(notifNudgeDismissedKey, const []);
  ref.invalidate(notifNudgeDismissedProvider);
  await keys.write(uncategorisedDismissedKey, const []);
  ref.invalidate(uncategorisedDismissedProvider);
  await _wipeLegacyPendingSettle(keys);
  await _wipeSavedUserName(ref, keys);
  if (gmail != null) await _revokeGmail(ref, gmail);
}

/// How long a wipe waits for Google or the host before moving on.
final wipeStepTimeoutProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 5),
);

/// Stops a running Gmail sync and forgets the link (no-op when not linked).
/// Returns the address that was linked. A store that fails does not fail
/// the wipe: the ledger the sync would write to is wiped next.
Future<String?> _detachGmail(Ref ref) async {
  try {
    return await ref.read(gmailLinkProvider).detach();
  } on Object {
    return null;
  }
}

/// Best effort, never a screen and time-boxed: a revoke that Google cannot
/// answer must not hold up or fail sign-out or account deletion. The
/// unconfirmed revoke is left to the user's Google account page.
Future<void> _revokeGmail(Ref ref, String email) async {
  try {
    await ref
        .read(gmailLinkProvider)
        .revokeQuietly(email)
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
Future<String?> readDataOwner(KeyStore keys) async {
  final bytes = await keys.read(dataOwnerKeyName);
  if (bytes == null || bytes.isEmpty) return null;
  return String.fromCharCodes(bytes);
}

/// Records [userId] as the owner of the data on this phone; false when the key
/// store would not take it.
Future<bool> writeDataOwner(Ref ref, String userId) async {
  try {
    await ref.read(keyStoreProvider).write(dataOwnerKeyName, userId.codeUnits);
    return true;
  } on Object {
    return false;
  }
}

/// The saved user name belongs to the account being wiped. Best effort: the
/// store cannot delete a key, so it is emptied.
Future<void> _wipeSavedUserName(Ref ref, KeyStore keys) async {
  try {
    await keys.write(savedUserNameKey, const []);
  } on Object {
    // A later sign-in's profile name replaces it.
  }
  ref.invalidate(savedUserNameProvider);
}
