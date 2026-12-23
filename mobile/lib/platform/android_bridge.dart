import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/services.dart' show PlatformException;

import 'contract.g.dart';

/// The error code `ContractHost.kt` throws when READ_SMS is not granted.
const permissionDeniedCode = 'permission-denied';

/// The error code `ContractHost.kt` throws for a page read before it has a
/// gate policy (the native side was recreated). Recoverable: the policy goes
/// down again with the next read.
const gateNotAppliedCode = 'gate-not-applied';

/// READ_SMS is no longer granted: the user revoked it. The import stops and
/// the ledger stays as it is.
final class SmsPermissionRevoked implements Exception {
  const SmsPermissionRevoked();

  @override
  String toString() => 'SmsPermissionRevoked';
}

/// The phone was wiped while the inbox was being read: nothing more may be
/// written.
final class LedgerWiped implements Exception {
  const LedgerWiped();
}

/// Reading the inbox failed for another reason. Recoverable: a later run
/// resumes from the stored cursor. Carries only the platform error code,
/// never message text.
final class SmsReadFailure implements Exception {
  const SmsReadFailure(this.code);

  final String code;

  @override
  String toString() => 'SmsReadFailure($code)';
}

/// The SMS inbox and permission, over the generated Pigeon host API. The host
/// is injected: tests use a fake at this platform boundary.
class AndroidBridge implements SmsArchive, SmsInboxTop {
  AndroidBridge(this._host, this._gate);

  final FincyHostApi _host;
  final GatePolicy _gate;
  bool _gateApplied = false;
  Future<bool> Function()? _mayWrite;

  /// Call at the start of each import run: the gate is pushed again with the
  /// next page, in case the native side was recreated while Dart lived on.
  /// A page is handed to the engine only while [mayWrite] answers true, else
  /// the run ends with [LedgerWiped].
  void newRun({Future<bool> Function()? mayWrite}) {
    _gateApplied = false;
    _mayWrite = mayWrite;
  }

  Future<SmsPermissionStateMsg> permissionState() => _host.smsPermissionState();

  Future<SmsPermissionStateMsg> requestPermission() =>
      _host.requestSmsPermission();

  Future<void> openSettings() => _host.openAppSettings();

  /// The original SMS found by sender, time and amount, for when its stored
  /// inbox id is missing or stale. Not found on iOS, without the permission,
  /// or when nothing in the [window] around [receivedAt] matches. Display
  /// only: the text is never stored (#6, #102).
  Future<SmsBodyMsg> findSmsBody({
    String? address,
    required DateTime receivedAt,
    Duration window = const Duration(minutes: 2),
    String? amountText,
  }) => _host.findSmsBody(
    address,
    receivedAt.millisecondsSinceEpoch,
    window.inMilliseconds,
    amountText,
  );

  @override
  Future<SmsPage> pageBefore(int? beforeId, int limit) =>
      _read(() => _host.inboxPageBefore(beforeId, limit));

  @override
  Future<SmsPage> pageAfter(int afterId, int limit) =>
      _read(() => _host.inboxPageAfter(afterId, limit));

  @override
  Future<SmsTop?> top() => _guard(() async {
    final top = await _host.inboxTop();
    return top == null
        ? null
        : SmsTop(id: top.id, receivedAtMillis: top.receivedAtMillis);
  });

  Future<SmsPage> _read(Future<InboxPageMsg> Function() page) async {
    final read = await _guard(() async {
      await _applyGate();
      return _toPage(await page());
    });
    final mayWrite = _mayWrite;
    if (mayWrite != null && !await mayWrite()) throw const LedgerWiped();
    return read;
  }

  /// Maps a platform failure to this bridge's errors.
  Future<T> _guard<T>(Future<T> Function() read) async {
    try {
      return await read();
    } on PlatformException catch (e) {
      if (e.code == permissionDeniedCode) throw const SmsPermissionRevoked();
      if (e.code == gateNotAppliedCode) _gateApplied = false;
      throw SmsReadFailure(e.code);
    }
  }

  /// The native gate fails closed until it has the patterns, so they go down
  /// before the first page of this bridge.
  Future<void> _applyGate() async {
    if (_gateApplied) return;
    final wire = _gate.toWire();
    await _host.applyGatePolicy(
      GatePolicyWireMsg(
        senderPattern: wire.senderPattern,
        currencyPattern: wire.currencyPattern,
        credentialPatterns: wire.credentialPatterns,
      ),
    );
    _gateApplied = true;
  }

  SmsPage _toPage(InboxPageMsg page) => SmsPage(
    admitted: [
      for (final m in page.admitted)
        IncomingSms(
          sender: m.sender,
          body: RawText(m.body),
          receivedAt: DateTime.fromMillisecondsSinceEpoch(
            m.receivedAtMillis,
            isUtc: true,
          ),
          inboxId: m.id,
        ),
    ],
    scanned: page.scanned,
    lowestId: page.lowestId,
    highestId: page.highestId,
  );
}
