import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/home_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/fincy_scaffold.dart';
import '../sorting/measure_size.dart';

/// The most lines a snack shows; longer text ends in an ellipsis so a small
/// phone at large text still has room for it.
const int snackMaxLines = 3;

/// How much of the screen's bottom the showing snack takes, from the bottom of
/// the scaffold up to the snack's top edge (its height plus the gap below it);
/// 0 when none shows. A page with pinned bottom buttons (Full view) pads its
/// content by it so the snack never covers them.
final ValueNotifier<double> fincySnackClearance = ValueNotifier<double>(0);

/// The snack that last published [fincySnackClearance]; only it may clear it.
Object? _clearanceOwner;

/// A bar pinned at the bottom of a page (a button row, an action bar): it
/// rises above a showing snack by [fincySnackClearance] so the snack never
/// covers its buttons, and settles back when the snack goes. The one place
/// that handles this for pinned bars: wrap the bar in it, never pad by the
/// clearance in a screen. The rise animates, instantly under reduced motion.
class FincyBottomBar extends StatelessWidget {
  const FincyBottomBar({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : FincyDurations.s;
    return ValueListenableBuilder<double>(
      valueListenable: fincySnackClearance,
      builder: (context, clearance, child) => AnimatedPadding(
        duration: duration,
        curve: FincyCurves.standard,
        padding: EdgeInsets.only(bottom: clearance),
        child: child,
      ),
      child: child,
    );
  }
}

/// Shows [message] as the one Fincy snackbar: a lit card floating
/// [ShellTokens.snackGap] above the bottom (above the home indicator, and
/// above the floating nav bar on a tab). A page with pinned bottom buttons
/// wraps them in [FincyBottomBar], which makes room through
/// [fincySnackClearance]. Swipe it sideways or down to
/// dismiss it.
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
  final hasAction = actionLabel != null;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ShellTokens.snackClear,
      elevation: 0,
      clipBehavior: Clip.none,
      padding: EdgeInsets.zero,
      // The swipes are the card's own (see _SnackCard), both axes.
      dismissDirection: DismissDirection.none,
      duration:
          duration ??
          (hasAction
              ? ShellTokens.snackActionDuration
              : ShellTokens.snackDuration),
      margin: const EdgeInsets.only(
        left: ShellTokens.snackGap,
        right: ShellTokens.snackGap,
        bottom: ShellTokens.snackGap,
      ),
      // Clear padding lifts the card above a floating nav bar.
      content: Builder(
        builder: (context) => Padding(
          padding: EdgeInsets.only(bottom: FincySnackLift.of(context)),
          child: _SwipeAway(
            messenger: messenger,
            child: _SnackCard(
              messenger: messenger,
              message: message,
              actionLabel: actionLabel,
              onAction: onAction,
              showClose: showClose,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Dismisses the snack on a sideways swipe (either way) or a downward one, and
/// publishes its size in [fincySnackClearance] while it shows.
class _SwipeAway extends StatefulWidget {
  const _SwipeAway({required this.messenger, required this.child});

  final ScaffoldMessengerState messenger;
  final Widget child;

  @override
  State<_SwipeAway> createState() => _SwipeAwayState();
}

class _SwipeAwayState extends State<_SwipeAway> {
  @override
  void dispose() {
    // After the frame: listeners rebuild, which a tree being torn down cannot.
    WidgetsBinding.instance.addPostFrameCallback((_) => _release());
    super.dispose();
  }

  void _publish(double height) {
    _clearanceOwner = this;
    fincySnackClearance.value = height + ShellTokens.snackGap;
  }

  /// Clears the clearance unless a newer snack has taken it over. A snack
  /// replacing this one mounts (and publishes) before this one disposes, so
  /// the owner, not the value, says whose it is: two snacks of equal height
  /// in a row must not zero it.
  void _release() {
    if (!identical(_clearanceOwner, this)) return;
    _clearanceOwner = null;
    fincySnackClearance.value = 0;
  }

  void _dismiss(DismissDirection _) => widget.messenger.removeCurrentSnackBar(
    reason: SnackBarClosedReason.dismiss,
  );

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: const ValueKey('snack-swipe-side'),
      onDismissed: _dismiss,
      child: Dismissible(
        key: const ValueKey('snack-swipe-down'),
        direction: DismissDirection.down,
        onDismissed: _dismiss,
        child: MeasureHeight(onHeight: _publish, child: widget.child),
      ),
    );
  }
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
