import 'dart:convert';
import 'dart:io';

import 'package:fincy/platform/contract.g.dart';
import 'package:flutter/services.dart' show PlatformException;

/// One inbox row for [FakeHostApi]: a synthetic message from `sms.json`.
InboxSmsMsg inboxRow(int id, String fixture, DateTime receivedAt) {
  final f =
      (jsonDecode(
                File(
                  'packages/fincy_engine/test/fixtures/sms.json',
                ).readAsStringSync(),
              )
              as List<Object?>)
          .cast<Map<String, Object?>>()
          .firstWhere((f) => f['name'] == fixture);
  return InboxSmsMsg(
    id: id,
    sender: f['sender']! as String,
    body: f['body']! as String,
    receivedAtMillis: receivedAt.millisecondsSinceEpoch,
  );
}

/// The platform boundary, faked: a synthetic inbox of rows that already passed
/// the gate, a settable permission, and counters for what was asked.
class FakeHostApi extends FincyHostApi {
  FakeHostApi({
    this.permission = SmsPermissionStateMsg.granted,
    this.requestResult = SmsPermissionStateMsg.granted,
    List<InboxSmsMsg>? inbox,
  }) : inbox = inbox ?? [];

  SmsPermissionStateMsg permission;

  /// What the system prompt answers; a grant also changes [permission].
  SmsPermissionStateMsg requestResult;

  /// Rows by id; ids need not be dense.
  final List<InboxSmsMsg> inbox;

  int requests = 0;
  int settingsOpened = 0;
  final policies = <GatePolicyWireMsg>[];
  final calls = <String>[];

  /// Paths passed to [excludeFromBackup], in call order.
  final excluded = <String>[];

  /// Makes [excludeFromBackup] throw (the iOS error code, never a path).
  bool excludeFails = false;

  /// Throws on page calls from this many calls on (1-based), or never.
  /// Page calls wait for this before answering, to pause a run mid-flight.
  Future<void>? hold;

  /// Notification peeks wait for this, to pause a drain mid-flight.
  Future<void>? notificationHold;

  /// Answer of [openUpiPayment]; the URIs it was given, in call order.
  OpenUpiResultMsg upiResult = OpenUpiResultMsg.opened;
  final upiUris = <String>[];

  /// The package each [openUpiPayment] call named, in call order.
  final upiPackages = <String?>[];

  /// What [listUpiApps] answers. A named package missing from this list is
  /// not installed: [openUpiPayment] answers noUpiApp for it.
  List<UpiAppMsg> upiApps = [];

  /// Makes [listUpiApps] throw.
  bool upiListFails = false;

  /// Makes [openUpiPayment] throw.
  bool upiFails = false;

  /// The pending launch route; [consumeLaunchRoute] hands it out once.
  String? launchRoute;

  /// Makes [consumeLaunchRoute] throw.
  bool launchFails = false;

  /// Notification access, the queued notifications [peekNotifications] hands
  /// out (oldest first, removed only by [ackNotifications]) and how often it
  /// was asked.
  bool notificationAccess = false;
  final notificationQueue = <NotificationMsg>[];
  final drainLimits = <int>[];
  final ackedIds = <String>[];
  int notificationSettingsOpened = 0;

  /// Runs once a batch is picked, so a notification can arrive mid-drain.
  void Function()? onPeek;

  /// Makes [peekNotifications] throw.
  bool drainFails = false;

  int? failFromPage;
  Object? pageError;

  /// The first this-many page calls answer an empty page, like the SMS
  /// provider while a just-granted READ_SMS has not reached it yet.
  int emptyReads = 0;

  int get pageCalls => calls.where((c) => c.startsWith('page')).length;

  @override
  Future<void> applyGatePolicy(GatePolicyWireMsg policy) async {
    calls.add('policy');
    policies.add(policy);
  }

  @override
  Future<SmsPermissionStateMsg> smsPermissionState() async {
    permissionChecks++;
    return permission;
  }

  /// Times the permission was read: one per import run.
  int permissionChecks = 0;

  @override
  Future<SmsPermissionStateMsg> requestSmsPermission() async {
    requests++;
    if (requestResult == SmsPermissionStateMsg.granted) {
      permission = requestResult;
    }
    return requestResult;
  }

  /// Times RECEIVE_SMS was asked for; a request grants it.
  int receiveRequests = 0;

  @override
  Future<bool> requestReceiveSms() async {
    receiveRequests++;
    receiveSms = true;
    return true;
  }

  /// What [setHideInRecents] was told, in call order.
  final hideInRecents = <bool>[];

  @override
  Future<void> setHideInRecents(bool hide) async => hideInRecents.add(hide);

  @override
  Future<void> openAppSettings() async => settingsOpened++;

  @override
  Future<void> excludeFromBackup(String path) async {
    excluded.add(path);
    if (excludeFails) {
      throw PlatformException(code: 'exclude-from-backup-failed');
    }
  }

  /// What [readSmsBody] answers, by inbox id; a missing id is not found.
  final bodies = <int, SmsBodyMsg>{};

  @override
  Future<SmsBodyMsg> readSmsBody(int inboxId, int receivedAtMillis) async {
    calls.add('read-body');
    return bodies[inboxId] ?? SmsBodyMsg(found: false);
  }

  /// What [findSmsBody] answers; null is not found. [findArgs] records the last call.
  SmsBodyMsg? foundBody;
  List<Object?>? findArgs;

  @override
  Future<SmsBodyMsg> findSmsBody(
    String? address,
    int receivedAtMillis,
    int windowMs,
    String? amountText,
  ) async {
    calls.add('find-body');
    findArgs = [address, receivedAtMillis, windowMs, amountText];
    return foundBody ?? SmsBodyMsg(found: false);
  }

  @override
  Future<List<UpiAppMsg>> listUpiApps() async {
    if (upiListFails) throw PlatformException(code: 'upi-list-failed');
    return upiApps;
  }

  @override
  Future<OpenUpiResultMsg> openUpiPayment(
    String uri,
    String? packageName,
  ) async {
    upiUris.add(uri);
    upiPackages.add(packageName);
    if (upiFails) throw PlatformException(code: 'upi-failed');
    if (packageName != null &&
        !upiApps.any((a) => a.packageName == packageName)) {
      return OpenUpiResultMsg.noUpiApp;
    }
    return upiResult;
  }

  /// Makes [notificationAccessState] throw this (a non-platform failure).
  Object? accessError;

  @override
  Future<bool> notificationAccessState() async {
    final error = accessError;
    if (error != null) throw error;
    return notificationAccess;
  }

  @override
  Future<void> openNotificationAccessSettings() async =>
      notificationSettingsOpened++;

  @override
  Future<List<NotificationMsg>> peekNotifications(int limit) async {
    drainLimits.add(limit);
    await notificationHold;
    if (drainFails) throw PlatformException(code: 'drain-failed');
    final batch = notificationQueue.take(limit).toList();
    onPeek?.call();
    return batch;
  }

  @override
  Future<void> clearNotifications() async => notificationQueue.clear();

  @override
  Future<void> ackNotifications(List<String> ids) async {
    ackedIds.addAll(ids);
    notificationQueue.removeWhere((m) => ids.contains(m.id));
  }

  /// Payment-alert calls, in call order, as short strings.
  final alertCalls = <String>[];
  final postedBatches = <AlertBatchMsg>[];
  final balanceGapAlerts = <BalanceGapAlertMsg>[];
  int balanceGapCancels = 0;

  @override
  Future<void> cancelBalanceGapAlert() async => balanceGapCancels++;

  @override
  Future<void> postBalanceGapAlert(BalanceGapAlertMsg msg) async =>
      balanceGapAlerts.add(msg);
  bool receiveSms = false;

  /// What [acquireIngestLease] answers.
  bool leaseGranted = true;

  @override
  Future<void> postPaymentAlerts(AlertBatchMsg batch) async {
    alertCalls.add('post');
    postedBatches.add(batch);
  }

  /// The queued Yes taps; [pendingAlertAccepts] hands them out and only
  /// [ackAlertAccepts] removes them. [acceptsFail] makes the read throw;
  /// [ackFailsFor] makes the ack of that ledger id throw.
  final accepts = <AlertAcceptMsg>[];
  bool acceptsFail = false;
  int? ackFailsFor;

  /// How often [pendingAlertAccepts] was called.
  int acceptTakes = 0;

  @override
  Future<List<AlertAcceptMsg>> pendingAlertAccepts() async {
    acceptTakes++;
    if (acceptsFail) throw StateError('accepts');
    return [...accepts];
  }

  @override
  Future<void> ackAlertAccepts(List<AlertAcceptMsg> done) async {
    if (done.any((a) => a.txnId == ackFailsFor)) throw StateError('ack');
    accepts.removeWhere(
      (a) => done.any((d) => d.txnId == a.txnId && d.category == a.category),
    );
  }

  @override
  Future<void> cancelPaymentAlerts(List<int> txnIds) async =>
      alertCalls.add('cancel:${txnIds.join(',')}');

  @override
  Future<void> cancelAllPaymentAlerts() async => alertCalls.add('cancelAll');

  @override
  Future<void> setPaymentAlerts(bool enabled) async =>
      alertCalls.add('enabled:$enabled');

  @override
  Future<void> setGmailBackground(bool enabled) async =>
      alertCalls.add('gmail:$enabled');

  @override
  Future<bool> receiveSmsGranted() async => receiveSms;

  @override
  Future<bool> acquireIngestLease(int timeoutMs) async {
    alertCalls.add('acquire:$timeoutMs');
    return leaseGranted;
  }

  @override
  Future<void> releaseIngestLease() async => alertCalls.add('release');

  @override
  Future<void> backgroundReadDone() async => alertCalls.add('bgDone');

  @override
  Future<void> ledgerChangedElsewhere() async =>
      alertCalls.add('ledgerChanged');

  @override
  Future<void> closePopup() async => alertCalls.add('closePopup');

  /// Routes the popup asked the app to open at, in call order.
  final openedAt = <String>[];

  @override
  Future<void> openAppAt(String route) async => openedAt.add(route);

  @override
  Future<String?> consumeLaunchRoute() async {
    if (launchFails) throw PlatformException(code: 'launch-failed');
    final route = launchRoute;
    launchRoute = null;
    return route;
  }

  @override
  Future<InboxPageMsg> inboxPageBefore(int? beforeId, int limit) async {
    await hold;
    _check('page-before');
    final rows =
        inbox.where((m) => beforeId == null || m.id < beforeId).toList()
          ..sort((a, b) => b.id.compareTo(a.id));
    return _page(rows.take(limit).toList());
  }

  @override
  Future<InboxPageMsg> inboxPageAfter(int afterId, int limit) async {
    await hold;
    _check('page-after');
    final rows = inbox.where((m) => m.id > afterId).toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    return _page(rows.take(limit).toList());
  }

  @override
  Future<InboxTopMsg?> inboxTop() async {
    await hold;
    _check('top');
    if (inbox.isEmpty) return null;
    final top = inbox.reduce((a, b) => a.id >= b.id ? a : b);
    return InboxTopMsg(id: top.id, receivedAtMillis: top.receivedAtMillis);
  }

  void _check(String call) {
    calls.add(call);
    if (permission != SmsPermissionStateMsg.granted) {
      throw PlatformException(code: 'permission-denied');
    }
    final from = failFromPage;
    if (from != null && pageCalls >= from) {
      throw pageError ?? PlatformException(code: 'read-failed');
    }
  }

  InboxPageMsg _page(List<InboxSmsMsg> rows) {
    if (emptyReads > 0) {
      emptyReads--;
      return InboxPageMsg(admitted: const [], scanned: 0);
    }
    final ids = rows.map((m) => m.id);
    return InboxPageMsg(
      admitted: rows,
      scanned: rows.length,
      lowestId: rows.isEmpty ? null : ids.reduce((a, b) => a < b ? a : b),
      highestId: rows.isEmpty ? null : ids.reduce((a, b) => a > b ? a : b),
    );
  }
}

/// Five rows, ids 10..50, the sample messages of the shell tests.
List<InboxSmsMsg> sampleInbox() => [
  inboxRow(10, 'axis_upi_debit', DateTime.utc(2026, 12, 5, 6)),
  inboxRow(20, 'hdfc_upi_sent', DateTime.utc(2026, 12, 6)),
  inboxRow(30, 'sbi_upi_debit', DateTime.utc(2026, 12, 7)),
  inboxRow(40, 'icici_upi_debit', DateTime.utc(2026, 12, 8)),
  inboxRow(50, 'hdfc_upi_credit', DateTime.utc(2026, 12, 9)),
];
