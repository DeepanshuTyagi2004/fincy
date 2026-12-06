import 'dart:async';

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../features/auth/sign_in_service.dart';
import '../auth/auth_state.dart';
import '../providers.dart';
import 'api_client.dart';
import 'session_store.dart';

/// The backend address; set per build with `--dart-define=FINCY_API_URL=...`.
const apiBaseUrl = String.fromEnvironment(
  'FINCY_API_URL',
  defaultValue: 'http://localhost:8080',
);

/// The address a build may talk to: a release build only over https (the
/// localhost default is for debug runs). Throws a [StateError] otherwise.
Uri checkedBaseUrl(String url, {required bool release}) {
  final uri = Uri.parse(url);
  if (release && uri.scheme != 'https') {
    throw StateError('FINCY_API_URL must be https in a release build');
  }
  return uri;
}

final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final sessionStoreProvider = Provider<SessionStore>(
  (ref) => SessionStore(ref.watch(keyStoreProvider)),
);

final deviceIdProvider = Provider<DeviceId>(
  (ref) => DeviceId(ref.watch(keyStoreProvider)),
);

/// The one API client. Any refresh the server refuses signs the user out.
final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(
    baseUrl: checkedBaseUrl(apiBaseUrl, release: kReleaseMode),
    client: ref.watch(httpClientProvider),
    sessions: ref.watch(sessionStoreProvider),
    device: ref.watch(deviceIdProvider),
    onSignedOut: () {
      // Explicit and forced sign-out alike: no Firebase or Google identity of
      // this user may stay live for the next person on the phone.
      unawaited(ref.read(signInServiceProvider).signOut());
      ref.read(authStateProvider.notifier).signOut();
    },
  ),
);
