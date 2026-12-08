import 'dart:ui';

/// The scanner screen (decision #91): small translucent controls and an aiming
/// frame over the camera picture. The picture is dark whatever the theme, so
/// these do not change with it.
abstract final class ScanLook {
  /// The frame's side, as a share of the screen's shorter side.
  static const double frameShare = .7;
  static const double frameRadius = 28;

  /// Length of a corner bracket's arm (longer than [frameRadius]).
  static const double bracketArm = 52;
  static const double bracketStroke = 3;
  static const double glowStroke = 6;
  static const double glowBlur = 8;
  static const double hairlineStroke = 1;

  /// A full pulse, in and out; each way takes half.
  static const Duration pulse = Duration(milliseconds: 1600);

  /// How far the frame grows at the top of a pulse (2%).
  static const double pulseGrow = .02;

  /// The glow's alpha at rest and the extra at the top of a pulse, and the
  /// same for the brackets.
  static const double glowRest = .10;
  static const double glowPulse = .14;
  static const double bracketRest = .8;
  static const double bracketPulse = .2;

  /// Dimmed picture outside the frame.
  static const Color scrim = Color(0x73000000);
  static const Color hairline = Color(0x2EFFFFFF);

  /// Floating control: dark glass, its ring, and its light content.
  static const Color glass = Color(0x66000000);
  static const Color glassRing = Color(0x24FFFFFF);
  static const Color onGlass = Color(0xFFF4F4F5);
  static const double glassBlur = 12;

  /// A state card (no picture behind it) over the plain screen.
  static const double cardAlpha = .78;
  static const double cardMaxWidth = 360;
  static const double cardMaxHeight = 340;

  /// Hint text shadow, so it reads on any picture.
  static const Color hintShadow = Color(0xB3000000);
  static const double hintShadowBlur = 6;

  static const double pillIcon = 20;

  /// Camera size asked for: 720p holds a QR in plenty of detail and decodes
  /// faster than a larger picture.
  static const Size resolution = Size(1280, 720);
}
