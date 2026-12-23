abstract final class PopupTokens {
  /// The most of the screen's height the popup may take, so the area above it
  /// stays tappable and the app underneath stays visible.
  static const double maxHeightFraction = .9;

  /// The check mark shown after the payment was saved.
  static const double checkSize = 72;

  /// The least height of the silk header.
  static const double headerHeight = 132;

  /// Category tiles in a row; fewer when large text needs the width.
  static const int tiles = 4;
  static const int largeTextTiles = 2;

  /// Category matches shown while searching.
  static const int matches = 3;
}
