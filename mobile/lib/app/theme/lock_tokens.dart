/// Locked card (prototype `.lk`): how the preview behind it is veiled.
abstract final class LockTokens {
  /// The lock card's share of the screen's height.
  static const double cardShare = .78;

  /// The same while a message shows over Unlock, so it covers no words.
  static const double cardShareWithNote = .64;

  static const double previewBlur = 7;
  static const double previewOpacity = .85;
}
