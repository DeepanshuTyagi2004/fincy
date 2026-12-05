import Flutter

/// iOS has no SMS inbox access: permission is `unsupported` and inbox pages
/// are empty. Ingestion on iOS goes through Shortcuts (docs/IOS_INGESTION.md).
final class ContractHost: FincyHostApi {
  func applyGatePolicy(policy: GatePolicyWireMsg) throws {}

  func smsPermissionState() throws -> SmsPermissionStateMsg { .unsupported }

  func requestSmsPermission(completion: @escaping (Result<SmsPermissionStateMsg, Error>) -> Void) {
    completion(.success(.unsupported))
  }

  func openAppSettings() throws {}

  func inboxPageBefore(beforeId: Int64?, limit: Int64) throws -> InboxPageMsg { emptyPage() }

  func inboxPageAfter(afterId: Int64, limit: Int64) throws -> InboxPageMsg { emptyPage() }

  private func emptyPage() -> InboxPageMsg {
    InboxPageMsg(admitted: [], scanned: 0, lowestId: nil, highestId: nil)
  }
}
