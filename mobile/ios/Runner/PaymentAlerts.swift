import Foundation
import UserNotifications

/// Local notifications for today's payments. Text comes from Dart and is never
/// logged. Permission is requested by Dart, not here.
enum PaymentAlerts {
  static let categoryId = "payment"
  static let splitAction = "split"
  static let changeAction = "change"
  private static let idPrefix = "pay-"

  private static let lock = NSLock()
  private static var pendingRoute: String?

  /// A route chosen by a notification tap, read once by `consumeLaunchRoute`.
  static func consumeRoute() -> String? {
    lock.lock(); defer { lock.unlock() }
    defer { pendingRoute = nil }
    return pendingRoute
  }

  /// Maps a tapped notification to a launch route and stores it. Body tap opens
  /// the payment; an action opens its popup.
  static func storeRoute(actionId: String, requestId: String) {
    guard requestId.hasPrefix(idPrefix) else { return }
    let id = requestId.dropFirst(idPrefix.count)
    let route: String
    switch actionId {
    case splitAction: route = "fincy://popup/split/\(id)"
    case changeAction: route = "fincy://popup/change/\(id)"
    case UNNotificationDefaultActionIdentifier: route = "/txn/\(id)"
    default: return
    }
    lock.lock(); defer { lock.unlock() }
    pendingRoute = route
  }

  static func post(_ batch: AlertBatchMsg) {
    let center = UNUserNotificationCenter.current()
    // One category for all payments: action titles are localised per post, so
    // use the first alert's labels.
    if let first = batch.alerts.first {
      let actions = [
        UNNotificationAction(identifier: splitAction, title: first.splitLabel, options: [.foreground]),
        UNNotificationAction(identifier: changeAction, title: first.changeLabel, options: [.foreground]),
      ]
      let category = UNNotificationCategory(
        identifier: categoryId,
        actions: actions,
        intentIdentifiers: [],
        hiddenPreviewsBodyPlaceholder: batch.publicText,
        options: []
      )
      center.setNotificationCategories([category])
    }
    // Yesterday's alerts: delivered requests in another thread.
    center.getDeliveredNotifications { delivered in
      let stale = delivered
        .filter { $0.request.content.threadIdentifier != batch.groupKey && $0.request.identifier.hasPrefix(idPrefix) }
        .map { $0.request.identifier }
      if !stale.isEmpty { center.removeDeliveredNotifications(withIdentifiers: stale) }
    }
    for alert in batch.alerts {
      let content = UNMutableNotificationContent()
      content.title = alert.title
      content.body = alert.body
      content.categoryIdentifier = categoryId
      content.threadIdentifier = batch.groupKey
      center.add(UNNotificationRequest(identifier: idPrefix + String(alert.txnId), content: content, trigger: nil))
    }
  }

  static func cancel(txnIds: [Int64]) {
    let ids = txnIds.map { idPrefix + String($0) }
    let center = UNUserNotificationCenter.current()
    center.removeDeliveredNotifications(withIdentifiers: ids)
    center.removePendingNotificationRequests(withIdentifiers: ids)
  }

  static func cancelAll() {
    let center = UNUserNotificationCenter.current()
    center.getDeliveredNotifications { delivered in
      let ids = delivered.map { $0.request.identifier }.filter { $0.hasPrefix(idPrefix) }
      center.removeDeliveredNotifications(withIdentifiers: ids)
    }
  }
}
