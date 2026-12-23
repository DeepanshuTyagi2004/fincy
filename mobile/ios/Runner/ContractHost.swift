import Flutter
import UIKit

/// iOS has no SMS inbox access: permission is `unsupported` and inbox pages
/// are empty. Ingestion on iOS goes through Shortcuts (docs/IOS_INGESTION.md).
final class ContractHost: FincyHostApi {
  func applyGatePolicy(policy: GatePolicyWireMsg) throws {}

  func smsPermissionState() throws -> SmsPermissionStateMsg { .unsupported }

  func requestSmsPermission(completion: @escaping (Result<SmsPermissionStateMsg, Error>) -> Void) {
    completion(.success(.unsupported))
  }

  func requestReceiveSms(completion: @escaping (Result<Bool, Error>) -> Void) {
    completion(.success(false))
  }

  func openAppSettings() throws {
    guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
    UIApplication.shared.open(url, options: [:], completionHandler: nil)
  }

  /// Keeps the ledger out of iCloud and iTunes backups. A missing file is fine
  /// (a -wal or -shm side file exists only while SQLite has it open). The error
  /// carries a code only: a path can reveal the app container.
  func excludeFromBackup(path: String) throws {
    var url = URL(fileURLWithPath: path)
    guard FileManager.default.fileExists(atPath: path) else { return }
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    do {
      try url.setResourceValues(values)
    } catch {
      throw PigeonError(code: "exclude-from-backup-failed", message: "could not exclude file from backup", details: nil)
    }
  }

  /// `canOpenURL` needs `upi` in LSApplicationQueriesSchemes (Info.plist). The
  /// URI goes through unchanged. Any scheme other than `upi` is refused.
  /// iOS cannot list apps: an empty list makes Dart hand the URI to the system.
  func listUpiApps() throws -> [UpiAppMsg] { [] }

  /// `packageName` is an Android concept and is ignored.
  func openUpiPayment(uri: String, packageName: String?) throws -> OpenUpiResultMsg {
    guard let url = URL(string: uri), url.scheme?.lowercased() == "upi", UIApplication.shared.canOpenURL(url) else { return .noUpiApp }
    UIApplication.shared.open(url, options: [:], completionHandler: nil)
    return .opened
  }

  /// Notification access is an Android feature: iOS never has it.
  func notificationAccessState() throws -> Bool { false }

  func openNotificationAccessSettings() throws {}

  func peekNotifications(limit: Int64) throws -> [NotificationMsg] { [] }
  func ackNotifications(ids: [String]) throws {}
  func clearNotifications() throws {}

  // Payment alerts post local notifications. iOS has no SMS inbox, popup or
  // ingest lease: those calls are no-ops. summaryTitle, summaryLines,
  // channelName and clearAtMillis are Android concepts and are ignored.
  func postPaymentAlerts(batch: AlertBatchMsg) throws { PaymentAlerts.post(batch) }
  func postBalanceGapAlert(msg: BalanceGapAlertMsg) throws {}
  func cancelBalanceGapAlert() throws {}
  func pendingAlertAccepts() throws -> [AlertAcceptMsg] { [] }
  func ackAlertAccepts(accepts: [AlertAcceptMsg]) throws {}
  func cancelPaymentAlerts(txnIds: [Int64]) throws { PaymentAlerts.cancel(txnIds: txnIds) }
  func cancelAllPaymentAlerts() throws { PaymentAlerts.cancelAll() }
  func setPaymentAlerts(enabled: Bool) throws { if !enabled { PaymentAlerts.cancelAll() } }
  func setGmailBackground(enabled: Bool) throws {}
  func receiveSmsGranted() throws -> Bool { false }
  func acquireIngestLease(timeoutMs: Int64, completion: @escaping (Result<Bool, Error>) -> Void) {
    completion(.success(true))
  }
  func releaseIngestLease() throws {}
  func backgroundReadDone() throws {}
  func ledgerChangedElsewhere() throws {}
  func closePopup() throws {}
  func openAppAt(route: String) throws {}
  // iOS has no such switch: the app's own cover is in the switcher's picture.
  func setHideInRecents(hide: Bool) throws {}

  func consumeLaunchRoute() throws -> String? { ScanLaunchFlag.consume() ?? PaymentAlerts.consumeRoute() }

  /// There is no inbox to read on iOS.
  func readSmsBody(inboxId: Int64, receivedAtMillis: Int64) throws -> SmsBodyMsg {
    SmsBodyMsg(body: nil, sender: nil, found: false)
  }

  func findSmsBody(address: String?, receivedAtMillis: Int64, windowMs: Int64, amountText: String?) throws -> SmsBodyMsg {
    SmsBodyMsg(body: nil, sender: nil, found: false)
  }

  func inboxPageBefore(beforeId: Int64?, limit: Int64) throws -> InboxPageMsg { emptyPage() }

  func inboxPageAfter(afterId: Int64, limit: Int64) throws -> InboxPageMsg { emptyPage() }

  func inboxTop() throws -> InboxTopMsg? { nil }

  private func emptyPage() -> InboxPageMsg {
    InboxPageMsg(admitted: [], scanned: 0, lowestId: nil, highestId: nil)
  }
}
