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

/// One inbox message read on demand to show the user. Carries text: wrap in
/// `RawText` on arrival, show it, never store or send it. [found] is false
/// (and the text null) when the message is gone, the id now holds a different
/// message, or the SMS permission is missing. Always false on iOS.
class SmsBodyMsg {
  SmsBodyMsg({this.body, this.sender, required this.found});

  String? body;
  String? sender;
  bool found;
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

/// One payment-app notification the listener queued. Carries text: wrap in
/// `RawText` on arrival. [id] names this one queued item; [key] is the system
/// notification key, which apps reuse; [postedAtMillis] is UTC epoch
/// milliseconds.
class NotificationMsg {
  NotificationMsg({
    required this.id,
    required this.key,
    required this.packageName,
    required this.title,
    required this.text,
    required this.postedAtMillis,
  });

  String id;
  String key;
  String packageName;
  String title;
  String text;
  int postedAtMillis;
}

/// The newest inbox row (#134): id and received time only, no text.
class InboxTopMsg {
  InboxTopMsg({required this.id, required this.receivedAtMillis});

  int id;
  int receivedAtMillis;
}

/// One payment notification. Carries text: built from the ledger on the Dart
/// side, shown by the platform, never stored there. [txnId] is the ledger id.
class PaymentAlertMsg {
  PaymentAlertMsg({
    required this.txnId,
    required this.title,
    required this.body,
    required this.splitLabel,
    required this.changeLabel,
    required this.occurredAtMillis,
    required this.subText,
    required this.badgeLetter,
    required this.badgeArgb,
    required this.amountPaise,
    required this.payee,
    this.acceptLabel,
    this.acceptCategory,
  });

  int txnId;
  String title;
  String body;
  String splitLabel;
  String changeLabel;

  /// When the payment happened, UTC epoch milliseconds: the notification's time.
  int occurredAtMillis;

  /// The category label under the app name; empty when there is none.
  String subText;

  /// The large icon's letter: the payee's first, upper-case; `₹` with no payee.
  String badgeLetter;

  /// The large icon's circle colour, as ARGB.
  int badgeArgb;

  /// The amount in paise: the Split popup's header before the ledger opens.
  /// 0 (and an empty [payee]) when amounts are hidden.
  int amountPaise;

  /// The payee text the split sheet shows, for that header. Goes only into the
  /// intent extras of the non-exported popup activity, never logged.
  String payee;

  /// The Yes button's label; null (with [acceptCategory]) when there is no
  /// suggested category and so no Yes button.
  String? acceptLabel;

  /// The category key the Yes button answers: the category the payment is
  /// sorted into, else Fincy's guess.
  String? acceptCategory;
}

/// One Yes tapped on a notification, waiting for the app to apply it. Holds a
/// ledger id and a category key, never text.
class AlertAcceptMsg {
  AlertAcceptMsg({required this.txnId, required this.category});

  int txnId;
  String category;
}

/// One balance-check notification: the bank's balance did not add up with the
/// payments Fincy saw. Carries text. [route] is the page a tap opens;
/// [publicTitle] is all the lock screen shows (no amount).
class BalanceGapAlertMsg {
  BalanceGapAlertMsg({
    required this.title,
    required this.body,
    required this.publicTitle,
    required this.route,
    required this.channelName,
  });

  String title;
  String body;
  String publicTitle;
  String route;
  String channelName;
}

/// A batch of payment notifications under one group. Carries text.
/// [clearAtMillis] is UTC epoch milliseconds, when the group clears itself.
class AlertBatchMsg {
  AlertBatchMsg({
    required this.alerts,
    required this.groupKey,
    required this.summaryTitle,
    required this.summaryLines,
    required this.publicText,
    required this.channelName,
    required this.clearAtMillis,
    required this.swipeAcceptHint,
    required this.swipeDismissHint,
  });

  List<PaymentAlertMsg> alerts;
  String groupKey;
  String summaryTitle;
  List<String> summaryLines;
  String publicText;
  String channelName;
  int clearAtMillis;

  /// The hint line under a notification's body on Android 14 and newer, where a
  /// swipe answers the alert: with a suggested category, and without one.
  String swipeAcceptHint;
  String swipeDismissHint;
}

@HostApi()
abstract class FincyHostApi {
  void applyGatePolicy(GatePolicyWireMsg policy);

  SmsPermissionStateMsg smsPermissionState();

  @async
  SmsPermissionStateMsg requestSmsPermission();

  /// Android: asks the system for RECEIVE_SMS alone (the payment alerts need
  /// it; an install that already has READ_SMS never asked). True when it is
  /// granted afterwards. iOS: false.
  @async
  bool requestReceiveSms();

  void openAppSettings();

  /// iOS: excludes the file at [path] from iCloud and iTunes backup. A missing
  /// file is ignored. Android: no-op (`allowBackup` is off). Errors carry a
  /// code only, never the path.
  void excludeFromBackup(String path);

  @TaskQueue(type: TaskQueueType.serialBackgroundThread)
  InboxPageMsg inboxPageBefore(int? beforeId, int limit);

  @TaskQueue(type: TaskQueueType.serialBackgroundThread)
  InboxPageMsg inboxPageAfter(int afterId, int limit);

  /// Android: the newest inbox row (highest `_id`) with its date, or null for
  /// an empty inbox. Reads no message text. iOS: null.
  @TaskQueue(type: TaskQueueType.serialBackgroundThread)
  InboxTopMsg? inboxTop();

  /// Android: the inbox message with `_id` [inboxId], only if its date is
  /// within 1 s of [receivedAtMillis] (Android reuses ids, #59). Display only.
  /// iOS: not found.
  @TaskQueue(type: TaskQueueType.serialBackgroundThread)
  SmsBodyMsg readSmsBody(int inboxId, int receivedAtMillis);

  /// Fallback for [readSmsBody] when the stored id is missing or stale: the
  /// inbox message received within [windowMs] of [receivedAtMillis] from
  /// sender [address] (prefix and suffix such as `VM-` and `-S` ignored, case
  /// ignored) that mentions [amountText]; the nearest in time wins. A null
  /// [address] or [amountText] drops that filter. Display only: the text is
  /// never stored (#6, #102). iOS: not found.
  @TaskQueue(type: TaskQueueType.serialBackgroundThread)
  SmsBodyMsg findSmsBody(
    String? address,
    int receivedAtMillis,
    int windowMs,
    String? amountText,
  );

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

  /// Android: whether the user has switched Fincy on under Notification
  /// access. iOS: always false.
  bool notificationAccessState();

  /// Android: opens the system Notification access screen. iOS: no-op.
  void openNotificationAccessSettings();

  /// Android: up to [limit] queued payment-app notifications, oldest first,
  /// left in the queue until [ackNotifications]. iOS: empty.
  @TaskQueue(type: TaskQueueType.serialBackgroundThread)
  List<NotificationMsg> peekNotifications(int limit);

  /// Android: removes the queued notifications with these [NotificationMsg.id]s,
  /// once the app has ingested them. Unknown ids are ignored. iOS: no-op.
  @TaskQueue(type: TaskQueueType.serialBackgroundThread)
  void ackNotifications(List<String> ids);

  /// Android: empties the notification queue (access switched off, or the
  /// user's data wiped). iOS: no-op.
  @TaskQueue(type: TaskQueueType.serialBackgroundThread)
  void clearNotifications();

  /// Android: posts [AlertBatchMsg.alerts] as new child notifications and
  /// (re)posts the group summary. iOS: no-op.
  void postPaymentAlerts(AlertBatchMsg batch);

  /// Android: posts one balance-check notification on the payment alerts
  /// channel, replacing the one before it; tapping it opens [BalanceGapAlertMsg.route].
  /// iOS: no-op.
  void postBalanceGapAlert(BalanceGapAlertMsg msg);

  /// Android: cancels the balance-check notification. The payment clear
  /// leaves it. iOS: no-op.
  void cancelBalanceGapAlert();

  /// Android: the Yes taps made on notifications and not yet acknowledged,
  /// oldest first. Does not clear them: an answer stays queued until
  /// [ackAlertAccepts], so a crash or a failed write loses none. iOS: empty.
  @TaskQueue(type: TaskQueueType.serialBackgroundThread)
  List<AlertAcceptMsg> pendingAlertAccepts();

  /// Android: removes the queued Yes taps equal to these (same id and same
  /// category; a newer tap for the id with another category stays). iOS: no-op.
  @TaskQueue(type: TaskQueueType.serialBackgroundThread)
  void ackAlertAccepts(List<AlertAcceptMsg> accepts);

  /// Android: cancels the payment notifications with these ledger ids; the
  /// summary goes when the last child does. iOS: no-op.
  void cancelPaymentAlerts(List<int> txnIds);

  /// Android: cancels every payment notification. iOS: no-op.
  void cancelAllPaymentAlerts();

  /// Android: the payment-alerts switch, so the native side knows whether to
  /// act on a received SMS while the app is closed. iOS: no-op.
  void setPaymentAlerts(bool enabled);

  /// Android: whether Gmail may wake the background read (alerts on,
  /// notifications granted and Gmail linked). While on, a notification posted
  /// by the Gmail app kicks a read and a 15-minute periodic read runs; off
  /// cancels both. iOS: no-op.
  void setGmailBackground(bool enabled);

  /// Android: whether RECEIVE_SMS is granted. iOS: false.
  bool receiveSmsGranted();

  /// Android: takes the cross-process ingest lease, waiting up to [timeoutMs];
  /// false when it could not be had. iOS: true.
  @async
  bool acquireIngestLease(int timeoutMs);

  /// Android: gives the ingest lease back. iOS: no-op.
  void releaseIngestLease();

  /// Android: the background read is finished. iOS: no-op.
  void backgroundReadDone();

  /// Android: tells other processes (popup, background reader) the ledger
  /// changed here. iOS: no-op.
  void ledgerChangedElsewhere();

  /// Android: closes the payment popup. iOS: no-op.
  void closePopup();

  /// Android popup: opens the app, at [route] when it is one the app accepts
  /// (the paywall, a payment page), and closes the popup. iOS: no-op (the
  /// popup there is inside the app).
  void openAppAt(String route);

  /// While [hide], the app switcher shows no picture of Fincy (the app lock is
  /// on). Android 13 and newer; older Android and iOS: no-op, where only the
  /// app's own cover over the screen applies.
  void setHideInRecents(bool hide);
}

/// Signals from the platform to Dart while the app is open (#134). They carry
/// no message data; Dart reads what changed through [FincyHostApi].
@FlutterApi()
abstract class FincyEventsApi {
  /// Android: the SMS inbox changed while the app is in the foreground.
  void inboxChanged();

  /// Android: a payment-app notification was queued while the app is open.
  void notificationQueued();

  /// Android: a received SMS asks the app to read the inbox in the background.
  void readInBackground();

  /// Android: another process changed the ledger; reload what is on screen.
  void ledgerChanged();
}
