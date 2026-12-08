// Single source of the Dart <-> native contract. Output paths live in
// `tool/gen_contract.dart`: run `dart run tool/gen_contract.dart` after
// editing; `--check` (run by `flutter test`) fails on drift.
import 'package:pigeon/pigeon.dart';

/// State of the SMS read permission. `unsupported` on iOS.
enum SmsPermissionStateMsg { granted, denied, permanentlyDenied, unsupported }

/// The gate's patterns, pushed down from the Dart parser bundle. Matched
/// case-insensitively with dot-matches-all.
class GatePolicyWireMsg {
  GatePolicyWireMsg({
    required this.senderPattern,
    required this.currencyPattern,
    required this.credentialPatterns,
  });

  String senderPattern;
  String currencyPattern;
  List<String> credentialPatterns;
}

/// One admitted inbox message. Carries text: wrap in `RawText` on arrival.
class InboxSmsMsg {
  InboxSmsMsg({
    required this.id,
    required this.sender,
    required this.body,
    required this.receivedAtMillis,
  });

  int id;
  String sender;
  String body;
  int receivedAtMillis;
}

/// One page of the inbox. [scanned] counts every row looked at; the ids span
/// all scanned rows, admitted or not, so the cursor always moves.
class InboxPageMsg {
  InboxPageMsg({
    required this.admitted,
    required this.scanned,
    this.lowestId,
    this.highestId,
  });

  List<InboxSmsMsg> admitted;
  int scanned;
  int? lowestId;
  int? highestId;
}

/// Result of handing a `upi://pay` URI to the phone's UPI apps.
enum OpenUpiResultMsg { opened, noUpiApp }

/// A UPI app installed on the phone that can open `upi://pay`.
class UpiAppMsg {
  UpiAppMsg({
    required this.packageName,
    required this.label,
    required this.icon,
  });

  String packageName;
  String label;

  /// PNG, about 96 px square.
  Uint8List icon;
}

@HostApi()
abstract class FincyHostApi {
  void applyGatePolicy(GatePolicyWireMsg policy);

  SmsPermissionStateMsg smsPermissionState();

  @async
  SmsPermissionStateMsg requestSmsPermission();

  void openAppSettings();

  /// iOS: excludes the file at [path] from iCloud and iTunes backup. A missing
  /// file is ignored. Android: no-op (`allowBackup` is off). Errors carry a
  /// code only, never the path.
  void excludeFromBackup(String path);

  @TaskQueue(type: TaskQueueType.serialBackgroundThread)
  InboxPageMsg inboxPageBefore(int? beforeId, int limit);

  @TaskQueue(type: TaskQueueType.serialBackgroundThread)
  InboxPageMsg inboxPageAfter(int afterId, int limit);

  /// The UPI apps that can open `upi://pay`, sorted by label. Android only;
  /// iOS cannot list apps and answers an empty list.
  List<UpiAppMsg> listUpiApps();

  /// Opens [uri] (a `upi://pay?...` string, passed on unchanged) in a UPI app.
  /// Android: in [packageName] when given, else the system chooser unless the
  /// user has a default app. iOS: `UIApplication.open`, [packageName] ignored.
  /// `noUpiApp` when nothing (or that package) on the phone handles it.
  OpenUpiResultMsg openUpiPayment(String uri, String? packageName);

  /// `/scan` once when the app was opened from the Quick Settings tile,
  /// the home-screen widget, the app shortcut or the iOS App Intent;
  /// null otherwise and after it has been read.
  String? consumeLaunchRoute();
}
