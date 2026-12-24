import 'package:flutter/painting.dart';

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
  /// The snackbar itself is clear: the lit card inside it is the surface.
  static const Color snackClear = Color(0x00000000);

  /// How long a snack stays: plain, and with an action (time to reach Undo).
  static const Duration snackDuration = Duration(seconds: 4);
  static const Duration snackActionDuration = Duration(seconds: 6);
}

/// The Home Notification access nudge (#160).
abstract final class NudgeTokens {
  /// How long a dismissal hides the Home nudge.
  static const Duration snooze = Duration(days: 7);
}
