import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/api/api_client.dart';
import '../../app/api/api_providers.dart';

/// Shortest and longest bank name the server takes (trimmed).
const bankNameMinLength = 2;
const bankNameMaxLength = 80;

/// Whether the build offers to send one masked bank message with a request.
/// Off until the privacy policy and the Play Data safety form say so.
final bankSampleProvider = Provider<bool>(
  (ref) => const bool.fromEnvironment('FINCY_BANK_SAMPLE'),
);

/// Tells Fincy which bank the user wants added. Sends the name, and the masked
/// [sample] only when the user ticked it. Keeps nothing on the phone.
abstract interface class BankRequestSender {
  /// Throws when the request could not be sent.
  Future<void> send(String name, {String? sample});
}

class ApiBankRequestSender implements BankRequestSender {
  const ApiBankRequestSender(this._api);

  final ApiClient _api;

  @override
  Future<void> send(String name, {String? sample}) async {
    await _api.post(
      '/v1/bank-requests',
      body: {'bankName': name.trim(), 'sample': ?sample},
    );
  }
}

final bankRequestProvider = Provider<BankRequestSender>(
  (ref) => ApiBankRequestSender(ref.watch(apiClientProvider)),
);
