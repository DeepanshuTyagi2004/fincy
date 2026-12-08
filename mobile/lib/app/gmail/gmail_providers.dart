import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../platform_services.dart';
import 'gmail_authorizer.dart';
import 'gmail_client.dart';

/// Google's side of the link. The real one needs a device and the owner's
/// Google Cloud config; tests override it with a fake.
final gmailAuthorizerProvider = Provider<GmailAuthorizer>(
  (ref) => const GoogleGmailAuthorizer(),
);

final gmailHttpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final gmailClientProvider = Provider<GmailClient>(
  (ref) => GmailClient(ref.watch(gmailHttpClientProvider)),
);
