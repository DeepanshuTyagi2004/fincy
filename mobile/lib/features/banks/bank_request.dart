import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/api/api_client.dart';
import '../../app/api/api_providers.dart';

/// Shortest and longest bank name the server takes (trimmed).
const bankNameMinLength = 2;
const bankNameMaxLength = 80;

/// Tells Fincy which bank the user wants added. Sends the name only, and
/// keeps nothing on the phone.
abstract interface class BankRequestSender {
  /// Throws when the request could not be sent.
  Future<void> send(String name);
}

class ApiBankRequestSender implements BankRequestSender {
  const ApiBankRequestSender(this._api);

  final ApiClient _api;

  @override
  Future<void> send(String name) async {
    await _api.post('/v1/bank-requests', body: {'bankName': name.trim()});
  }
}

final bankRequestProvider = Provider<BankRequestSender>(
  (ref) => ApiBankRequestSender(ref.watch(apiClientProvider)),
);
