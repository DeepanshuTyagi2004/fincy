import 'package:flutter/painting.dart';

import 'tokens.dart';

/// Sizes for the Insights category breakdown and the Add screen (Home area).
abstract final class InsightsTokens {
  /// Most slices drawn; the rest join "Other".
  static const int maxSlices = 6;
}

abstract final class AddTokens {
  /// Most lines the note field grows to before it scrolls.
  static const int noteLines = 3;
}

abstract final class ShellTokens {
  /// The gap around a snackbar: its side margins, and how far it floats above
  /// the bottom (the home indicator, or the floating nav bar on a tab).
  static const double snackGap = Space.s16;

  /// The snackbar itself is clear: the lit card inside it is the surface.
  static const Color snackClear = Color(0x00000000);

  /// The snackbar card's corner radius and inner padding.
  static const double snackRadius = Radii.small;
  static const EdgeInsets snackPadding = EdgeInsets.symmetric(
    horizontal: Space.s16,
    vertical: Space.s8,
  );

  /// How long a snack stays: plain, and with an action (time to reach Undo).
  static const Duration snackDuration = Duration(seconds: 4);
  static const Duration snackActionDuration = Duration(seconds: 6);
}

/// The Home Notification access nudge (#160).
abstract final class NudgeTokens {
  /// How long a dismissal hides the Home nudge.
  static const Duration snooze = Duration(days: 7);
}
