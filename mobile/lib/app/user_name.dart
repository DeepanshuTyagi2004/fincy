import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/sign_in_controller.dart';
import '../features/profile/profile_providers.dart';
import 'key_store.dart';
import 'providers.dart';

/// Where the last known user name is kept, so the own-name transfer rule
/// (#86) works before `/v1/me` answers and while offline. A wipe empties it.
const savedUserNameKey = 'user_name';

/// Saves [name] as the last known user name.
Future<void> saveUserName(KeyStore keys, String name) =>
    keys.write(savedUserNameKey, utf8.encode(name));

/// The saved user name; empty when none is saved or it cannot be read.
final savedUserNameProvider = FutureProvider<String>((ref) async {
  try {
    final bytes = await ref.watch(keyStoreProvider).read(savedUserNameKey);
    return bytes == null ? '' : utf8.decode(bytes, allowMalformed: true).trim();
  } on Object {
    return '';
  }
});

/// The signed-in user's name for the Home greeting: the profile name, else
/// the name sign-in knew, else the saved one, else empty (no name line).
final userNameProvider = Provider<String>((ref) {
  final profile = ref.watch(profileProvider).value?.name.trim() ?? '';
  if (profile.isNotEmpty) return profile;
  final signedIn = ref.watch(signedInNameProvider)?.trim() ?? '';
  if (signedIn.isNotEmpty) return signedIn;
  return ref.watch(savedUserNameProvider).value ?? '';
});
