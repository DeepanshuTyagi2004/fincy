import 'package:flutter/painting.dart';

/// Sizes of the Splits screens, each defined once.
abstract final class SplitsTokens {
  /// Avatar sizes: a row and a member chip.
  static const double rowOrb = 40;
  static const double chipOrb = 24;

  /// A person chip's blank while the people load.
  static const double placeholderChipWidth = 96;
  static const double placeholderChipHeight = 32;
  static const int waitSeconds = 10;

  /// The narrowest row with room for its button on the right.
  static const double inlineActionWidth = 320;

  /// Most members shown on a group before the rest are left out.
  static const int maxRingOrbs = 5;

  /// Avatars overlapped in a group row stack.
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

  /// Grid of people (new group, group members): the avatar, the gap to its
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

  /// Lines a split's note takes in its row before it is cut.
  static const int noteMaxLines = 2;

  /// Selected ring and tab underline thickness (How step).
  static const double selectStroke = 2;

  /// The wait's drain line, and a day's split box.
  static const double drainWidth = 160;
  static const double useBoxHeight = 44;

  /// How long the server has to say what a new split meets; after that the
  /// form opens and the wait appears on save.
  static const Duration allowanceWait = Duration(seconds: 2);

  /// A group to pick on the Who step.
  static const double groupCardWidth = 156;
  static const double groupPickHeight = 112;

  /// A cover grows with the text up to this scale.
  static const double coverMaxScale = 1.4;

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
