/// All transactions summary card (prototype `.txsum`) and the inbox hero.
abstract final class TxInboxTokens {
  /// Month rings box, the dot arc inside and its dots (prototype `rings(112)`,
  /// `dotArc(24, ..., radius 30)`).
  static const double monthRings = 112;
  static const double monthArcRadius = 30;
  static const int monthArcDots = 24;

  /// The "+amount in" pill fill and line strength (prototype `.pill.ac`).
  static const double inFillAlpha = .14;
  static const double inLineAlpha = .35;

  /// Corner radius of the search box (prototype `.sp-note`).
  static const double searchRadius = 16;

  /// Inbox hero rings (prototype `rings(150)`) and the satellite angles.
  static const double inboxRings = 150;
  static const double inboxBell = 44;
  static const double newAngle = 300;
  static const double totalAngle = 120;

  /// Inbox row: width of the unread-dot column and icon column.
  static const double dotColumn = 8;
  static const double iconColumn = 24;
}
