import 'contract.g.dart';

/// Opens a `upi://pay` URI in the phone's UPI app, and reads the launch route
/// of the "Fincy Scan" entry points. Over the Pigeon host; tests use a fake.
class UpiHandoff {
  UpiHandoff(this._host);

  final FincyHostApi _host;

  /// True when a UPI app took the URI; false when the phone has none.
  Future<bool> open(String uri) async =>
      await _host.openUpiPayment(uri) == OpenUpiResultMsg.opened;

  /// `/scan` once when the app was opened to scan, else null.
  Future<String?> consumeLaunchRoute() => _host.consumeLaunchRoute();
}
