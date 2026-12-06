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
}
