import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/sign_in_controller.dart';
import '../features/profile/profile_providers.dart';

/// The signed-in user's name for the Home greeting: the profile name, else
/// the name sign-in knew, else empty (no name line).
final userNameProvider = Provider<String>((ref) {
  final profile = ref.watch(profileProvider).value?.name.trim() ?? '';
  if (profile.isNotEmpty) return profile;
  return ref.watch(signedInNameProvider)?.trim() ?? '';
});
