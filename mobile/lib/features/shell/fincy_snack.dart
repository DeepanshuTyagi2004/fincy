import 'package:flutter/material.dart';

import '../../app/theme/home_tokens.dart';
import '../../app/theme/tokens.dart';

/// Shows [message] as a floating snackbar lifted clear of the floating nav
/// bar and of a screen's pinned bottom buttons, so it never covers them.
void showFincySnack(ScaffoldMessengerState messenger, String message) =>
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.only(
          left: Space.s16,
          right: Space.s16,
          bottom: ShellTokens.snackLift,
        ),
        content: Text(message),
      ),
    );
