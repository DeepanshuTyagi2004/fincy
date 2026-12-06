import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../auth/auth_state.dart';
import '../providers.dart';
import 'api_client.dart';
import 'session_store.dart';

/// The backend address; set per build with `--dart-define=FINCY_API_URL=...`.
const apiBaseUrl = String.fromEnvironment(
  'FINCY_API_URL',
  defaultValue: 'http://localhost:8080',
);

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
    baseUrl: Uri.parse(apiBaseUrl),
    client: ref.watch(httpClientProvider),
    sessions: ref.watch(sessionStoreProvider),
    device: ref.watch(deviceIdProvider),
    onSignedOut: () => ref.read(authStateProvider.notifier).signOut(),
  ),
);
