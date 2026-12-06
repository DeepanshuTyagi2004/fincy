import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The signed-in user's first name for the Home greeting; empty until known.
/// Integration points this at the profile.
final userNameProvider = Provider<String>((ref) => '');
