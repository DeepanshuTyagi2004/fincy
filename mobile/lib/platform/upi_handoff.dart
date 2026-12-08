import 'dart:typed_data';

import 'contract.g.dart';

/// A UPI app installed on the phone.
class UpiApp {
  const UpiApp({
    required this.packageName,
    required this.label,
    required this.icon,
  });

  final String packageName;
  final String label;

  /// PNG, about 96 px square.
  final Uint8List icon;
}

/// Opens a `upi://pay` URI in the phone's UPI app, and reads the launch route
/// of the scan entry points. Over the Pigeon host; tests use a fake.
class UpiHandoff {
  UpiHandoff(this._host);

  final FincyHostApi _host;

  /// The UPI apps that can open a payment, sorted by label. Empty on iOS.
  Future<List<UpiApp>> apps() async => [
    for (final a in await _host.listUpiApps())
      UpiApp(packageName: a.packageName, label: a.label, icon: a.icon),
  ];

  /// True when a UPI app took the URI; false when the phone has none, or
  /// [packageName] is no longer installed. With a [packageName] only that app
  /// is tried.
  Future<bool> open(String uri, {String? packageName}) async =>
      await _host.openUpiPayment(uri, packageName) == OpenUpiResultMsg.opened;

  /// `/scan` once when the app was opened to scan, else null.
  Future<String?> consumeLaunchRoute() => _host.consumeLaunchRoute();
}
