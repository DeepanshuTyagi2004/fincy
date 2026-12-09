import 'package:flutter/material.dart';

import '../../app/theme/home_tokens.dart';
import '../../app/theme/tokens.dart';

/// The most lines a snack shows; longer text ends in an ellipsis so a small
/// phone at large text still has room for it.
const int snackMaxLines = 3;

/// The most of the screen height the lift may take, so the snack always fits
/// above the floating nav bar on a short screen.
const double snackMaxLiftShare = 0.15;

/// Shows [message] as a floating snackbar lifted clear of the floating nav
/// bar and of a screen's pinned bottom buttons, so it never covers them. On a
/// short screen the lift shrinks and the text is capped so it stays on screen.
void showFincySnack(ScaffoldMessengerState messenger, String message) {
  final height = MediaQuery.sizeOf(messenger.context).height;
  messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      margin: EdgeInsets.only(
        left: Space.s16,
        right: Space.s16,
        bottom: ShellTokens.snackLift < height * snackMaxLiftShare
            ? ShellTokens.snackLift
            : height * snackMaxLiftShare,
      ),
      content: Text(
        message,
        maxLines: snackMaxLines,
        overflow: TextOverflow.ellipsis,
      ),
    ),
  );
}
