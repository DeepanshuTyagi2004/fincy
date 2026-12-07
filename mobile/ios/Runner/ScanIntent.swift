import AppIntents
import Foundation

/// Set by the "Scan to pay" App Intent, read once by `ContractHost.consumeLaunchRoute`.
enum ScanLaunchFlag {
  private static let lock = NSLock()
  private static var pending = false

  static func set() {
    lock.lock(); defer { lock.unlock() }
    pending = true
  }

  /// `/scan` once after the intent ran, else nil.
  static func consume() -> String? {
    lock.lock(); defer { lock.unlock() }
    guard pending else { return nil }
    pending = false
    return "/scan"
  }
}

/// Opens Fincy on the scanner. Reachable from Siri, Shortcuts, the Action
/// button, Back Tap and a Control Center shortcut. Unbuilt here (no Xcode).
@available(iOS 16.0, *)
struct ScanToPayIntent: AppIntent {
  static var title: LocalizedStringResource = "Scan to pay"
  static var openAppWhenRun: Bool = true

  func perform() async throws -> some IntentResult {
    ScanLaunchFlag.set()
    return .result()
  }
}

@available(iOS 16.0, *)
struct FincyShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: ScanToPayIntent(),
      phrases: ["Scan to pay with \(.applicationName)"],
      shortTitle: "Scan to pay",
      systemImageName: "qrcode.viewfinder"
    )
  }
}
