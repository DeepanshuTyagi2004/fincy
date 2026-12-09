import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/home_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../widgets/fincy_card.dart';

/// The most lines a snack shows; longer text ends in an ellipsis so a small
/// phone at large text still has room for it.
const int snackMaxLines = 3;

/// The most of the screen height the lift may take, so the snack always fits
/// above the floating nav bar on a short screen.
const double snackMaxLiftShare = 0.15;

/// Shows [message] as the one Fincy snackbar: a lit card floating clear of the
/// nav bar and of a screen's pinned bottom buttons, so it never covers them.
/// On a short screen the lift shrinks and the text is capped so it stays on
/// screen.
///
/// [actionLabel] adds an accent text button (48 dp target) that runs
/// [onAction] and closes the snack. [showClose] adds a close icon instead for
/// a notice that stays until dismissed. The snack stays 4 s, or 6 s with an
/// action; [duration] overrides both.
void showFincySnack(
  ScaffoldMessengerState messenger,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
  Duration? duration,
  bool showClose = false,
}) {
  final height = MediaQuery.sizeOf(messenger.context).height;
  final hasAction = actionLabel != null;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ShellTokens.snackClear,
      elevation: 0,
      clipBehavior: Clip.none,
      padding: EdgeInsets.zero,
      duration:
          duration ??
          (hasAction
              ? ShellTokens.snackActionDuration
              : ShellTokens.snackDuration),
      margin: EdgeInsets.only(
        left: Space.s16,
        right: Space.s16,
        bottom: ShellTokens.snackLift < height * snackMaxLiftShare
            ? ShellTokens.snackLift
            : height * snackMaxLiftShare,
      ),
      content: _SnackCard(
        messenger: messenger,
        message: message,
        actionLabel: actionLabel,
        onAction: onAction,
        showClose: showClose,
      ),
    ),
  );
}

class _SnackCard extends StatelessWidget {
  const _SnackCard({
    required this.messenger,
    required this.message,
    required this.actionLabel,
    required this.onAction,
    required this.showClose,
  });

  final ScaffoldMessengerState messenger;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool showClose;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final body = Theme.of(context).textTheme.bodyMedium!;
    final label = actionLabel;
    return FincyCard(
      raised: true,
      radius: ShellTokens.snackRadius,
      padding: ShellTokens.snackPadding,
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              maxLines: snackMaxLines,
              overflow: TextOverflow.ellipsis,
              style: body.copyWith(color: colors.text),
            ),
          ),
          if (label != null)
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: colors.accent,
                minimumSize: const Size(Space.minTarget, Space.minTarget),
              ),
              onPressed: () {
                messenger.hideCurrentSnackBar();
                onAction?.call();
              },
              child: Text(label, style: body.copyWith(color: colors.accent)),
            ),
          if (showClose)
            IconButton(
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              constraints: const BoxConstraints(
                minWidth: Space.minTarget,
                minHeight: Space.minTarget,
              ),
              icon: Icon(Icons.close, color: colors.text),
              onPressed: messenger.hideCurrentSnackBar,
            ),
        ],
      ),
    );
  }
}
