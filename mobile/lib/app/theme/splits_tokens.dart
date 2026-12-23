import 'package:flutter/painting.dart';

/// Sizes of the Splits screens, each defined once.
abstract final class SplitsTokens {
  /// Orb sizes: a row avatar, the overlapped stack on a group row, a member
  /// chip and the hero orb of a person.
  static const double rowOrb = 40;
  static const double stackOrb = 36;
  static const double stackStep = 24;
  static const double chipOrb = 24;
  static const double personOrb = 72;

  /// A person chip's blank while the people load.
  static const double placeholderChipWidth = 96;
  static const double placeholderChipHeight = 32;

  /// Group screen rings and the orbs that sit on them.
  static const double groupRings = 260;
  static const double settleRings = 220;
  static const double countdownRings = 220;
  static const double blockRings = 240;
  static const double ringOrb = 44;
  static const double centreOrb = 64;

  /// Countdown: dot arc radius and the seconds to wait (decision #65).
  static const double arcRadius = 100;
  static const int waitSeconds = 10;

  /// Dots in the countdown arc; it drains as the seconds pass.
  static const int arcDots = 60;

  /// Angles (degrees, 0 = top) of the member orbs on the group rings.
  static const List<double> orbAngles = [0, 70, 160, 250, 310];

  /// The user's own orb on the settle rings, and the block screen satellites.
  static const double settleMeAngle = 180;
  static const double blockAngleA = 70;
  static const double blockAngleB = 250;

  /// Members shown on the group rings before the rest are left out.
  static const int maxRingOrbs = 5;

  /// Orbs overlapped in a group row stack.
  static const int maxStack = 3;

  /// Lines the split popup's pinned message may take before it is cut.
  static const int pinnedMessageLines = 2;

  /// Photos: most on one split, a thumbnail's side and its corner badge, the
  /// pixel caps and JPEG quality of a pick (a group photo is smaller).
  static const int maxPhotos = 4;
  static const double photoThumb = 64;
  static const double photoBadge = 24;
  static const double photoBadgeIcon = 16;
  static const double photoOverhang = 20;
  static const double photoRingStroke = 3;
  static const double photoMaxSide = 1600;
  static const double groupPhotoMaxSide = 512;
  static const int photoQuality = 80;

  /// Orb grid of people (new group, group members): the orb, the gap to its
  /// dashed ring, a tile's width, the check badge and the faded opacity.
  static const double gridOrb = 52;
  static const double gridRingGap = 4;
  static const double gridTileWidth = 84;
  static const double gridCheck = 18;
  static const double gridCheckBorder = 2;
  static const int gridNoteLines = 2;
  static const double dimmed = .55;

  /// Group settings: the cover's least height.
  static const double settingsCover = 200;

  /// New group: the big avatar orb.
  static const double newGroupOrb = 96;

  /// Lines a split's note takes in its row before it is cut.
  static const int noteMaxLines = 2;

  /// Receipt dotted divider: dot spacing and radius.
  static const double dotStep = 4;
  static const double dotRadius = .75;

  /// Selected ring and tab underline thickness (How step).
  static const double selectStroke = 2;

  /// The wait's drain line, and a day's split box.
  static const double drainWidth = 160;
  static const double useBoxHeight = 44;

  /// How long the server has to say what a new split meets; after that the
  /// form opens and the wait appears on save.
  static const Duration allowanceWait = Duration(seconds: 2);

  /// A group to pick on the Who step.
  static const double groupCardWidth = 120;

  /// The shade under a group cover's words.
  static const Color coverShade = Color(0xB3000000);

  /// Cover opacities: the shade's top, a button's fill and a face's edge.
  static const double coverShadeTop = .1;
  static const double coverButtonFill = .55;
  static const double coverFaceEdge = .2;

  /// Lines a group's name takes before it is cut.
  static const int nameLines = 2;

  /// The diamond beside a person's history row.
  static const double historyMarkRadius = 3;
  static const double historyMarkStroke = 1.5;

  /// How far back "This week" goes on a group's filter.
  static const Duration filterWeek = Duration(days: 7);

  /// Invite message field: longest height in lines.
  static const int inviteMessageMaxLines = 6;
}
