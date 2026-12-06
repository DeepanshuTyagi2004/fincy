import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/splits/pending_people.dart';
import '../features/splits/pending_settle.dart';
import 'import_controller.dart';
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
/// and rules (the engine), pending split people, the entitlement cache and
/// the first-run flag. A running import is stopped first, or it would insert
/// again after the wipe. Throws [LocalWipeFailed] when the engine fails.
Future<void> wipeLocalData(Ref ref) async {
  await ref.read(importControllerProvider.notifier).stop();
  try {
    await ref.read(engineProvider).wipe();
  } on Object {
    throw const LocalWipeFailed();
  }
  final keys = ref.read(keyStoreProvider);
  await wipePendingPeople(keys);
  await ref.read(entitlementControllerProvider.notifier).clear();
  await clearOnboarded(keys);
  await PendingSettleStore(keys).clear();
}

/// Stands for an owner that could not be read; never a real user id.
const unreadableOwner = '\u0000unreadable';

/// Whose data is on this phone; null when no one's (a fresh install).
Future<String?> readDataOwner(Ref ref) async {
  try {
    final bytes = await ref.read(keyStoreProvider).read(dataOwnerKeyName);
    if (bytes == null || bytes.isEmpty) return null;
    return String.fromCharCodes(bytes);
  } on Object {
    // Unreadable: fail safe. A value no user id equals makes the sign-in wipe.
    return unreadableOwner;
  }
}

/// Records [userId] as the owner of the data on this phone. Best effort.
Future<void> writeDataOwner(Ref ref, String userId) async {
  try {
    await ref.read(keyStoreProvider).write(dataOwnerKeyName, userId.codeUnits);
  } on Object {
    // A failed write only means the next sign-in sees no owner.
  }
}
