/// First-run screens (prototype `fpage`, `.frh`, `.fb`): the hero rings of each
/// screen and the satellites on them. Angles are degrees, 0 at the top, going
/// clockwise.
abstract final class FirstRunTokens {
  /// The share of the screen height the bottom action block may take before it
  /// scrolls on its own, so a tall block on a small screen never pushes the
  /// hero out of reach.
  static const double actionsMaxShare = .6;

  /// The most of the content's height each soft scroll edge may cover.
  static const double edgeFadeMaxShare = .5;

  /// The least height the hero art (wordmark and rings) shrinks to so the
  /// hero fits without scrolling; below this it keeps the size and scrolls.
  static const double heroArtMin = 160;

  /// Ring box sizes (prototype `rings(size)`).
  static const double signInRings = 248;
  static const double otpRings = 264;
  static const double nameRings = 264;
  static const double swipeRings = 262;
  static const double smsRings = 184;
  static const double shortcutsRings = 180;
  static const double notifRings = 220;
  static const double importRings = 256;
  static const double deniedRings = 200;
  static const double failedRings = 260;
  static const double lockRings = 272;
  static const double welcomeRings = 248;

  /// Centre objects: orbs, glyph discs and the glyphs inside them.
  static const double signInOrb = 108;
  static const double nameOrb = 116;
  static const double lockOrb = 128;
  static const double swipeOrbSmall = 64;
  static const double swipeOrbPrivacy = 96;

  /// Share of an orb's width that each next orb in the overlap adds (the
  /// prototype overlaps them by 16 of 64).
  static const double orbOverlap = .75;
  static const double discSms = 92;
  static const double discShortcuts = 84;
  static const double discNotif = 96;
  static const double discAlert = 108;
  static const double glyph = 40;

  /// The SMS card and the parsed row inside the first swipe page's rings.
  static const double swipeCardWidth = 190;

  /// The width the resend countdown may use inside its dot arc.
  static const double otpCenterWidth = 120;
  static const double otpArcRadius = 76;
  static const int otpArcDots = 40;

  /// The import arc, and the width of the count it holds.
  static const double importArcRadius = 98;
  static const int importArcDots = 48;
  static const double importCenterWidth = 150;

  /// Number tiles: dot step and radius of the count.
  static const double tileDotStep = 4;
  static const double tileDotRadius = 1.6;
  static const double bigDotStep = 5;
  static const double bigDotRadius = 2;

  /// The dot-matrix wordmark at the top of Welcome and Sign-in (prototype
  /// `.wm`: `dmS('fincy', {step: 7, r: 2.8})`) and the gap under it.
  static const double wordmarkStep = 7;
  static const double wordmarkDot = 2.8;

  /// The re-verify hero rings.
  static const double reverifyRings = 248;

  /// The swipe pages' indicator: the current page is a pill this wide.
  static const double pageDotActive = 22;

  /// Satellite angles per screen, in the order the screen lists them.
  static const List<double> signInAngles = [300, 52, 128, 240];
  static const List<double> otpAngles = [320, 118];
  static const List<double> nameAngles = [296, 62, 198];
  static const List<double> swipeCategoryAngles = [330, 30, 150, 210];
  static const List<double> swipeSplitAngles = [0, 128, 232];
  static const List<double> swipePrivacyAngles = [0, 130, 236];
  static const List<double> chipAngles = [318, 42, 218, 142];
  static const List<double> pairAngles = [320, 140];
  static const List<double> failedAngles = [310, 130];
  static const List<double> lockAngles = [322, 50, 214];
  static const List<double> welcomeAngles = [300, 52, 200];
}
