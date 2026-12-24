import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/frame_tokens.dart';
import '../../app/theme/home_tokens.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/tokens.dart';
import '../../widgets/measure_height.dart';
import '../../widgets/silk.dart';
import '../../widgets/fincy_scaffold.dart';

/// The most lines a snack shows; longer text ends in an ellipsis so a small
/// phone at large text still has room for it.
const int snackMaxLines = 3;

/// How much of the screen's bottom the showing snack takes: its height, above
/// the home indicator; 0 when none shows. A page with pinned bottom buttons (Full view) pads its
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

/// Shows [message] as the one Fincy snackbar: an ink bar across the bottom
/// edge (its ink runs under the home indicator), or resting on the floating
/// nav bar on a tab. A page with pinned bottom buttons
/// wraps them in [FincyBottomBar], which makes room through
/// [fincySnackClearance]. Swipe it sideways or down to
/// dismiss it.
///
/// [actionLabel] adds an underlined text button (48 dp target) that runs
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
  final lift = fincySnackNavLift();
  _hideIsland();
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
      // Above the floating nav bar when the page on top has one.
      margin: EdgeInsets.only(bottom: lift),
      content: _SwipeAway(
        messenger: messenger,
        child: _SnackCard(
          messenger: messenger,
          toEdge: lift == 0,
          message: message,
          actionLabel: actionLabel,
          onAction: onAction,
          showClose: showClose,
        ),
      ),
    ),
  );
}

/// Takes the showing snack away, and any waiting behind it: for an offer (an
/// Undo) that no longer applies.
void hideFincySnacks(ScaffoldMessengerState? messenger) =>
    messenger?.clearSnackBars();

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
    fincySnackClearance.value = height;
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
    required this.toEdge,
    required this.message,
    required this.actionLabel,
    required this.onAction,
    required this.showClose,
  });

  final ScaffoldMessengerState messenger;

  /// No nav bar under the snack: its ink goes on to the screen's edge.
  final bool toEdge;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool showClose;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final label = actionLabel;
    final under = toEdge ? MediaQuery.viewPaddingOf(context).bottom : 0.0;
    final ink = colors.askInk;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // The home indicator sits on the bar's own ink.
        if (under > 0)
          Positioned(
            left: 0,
            right: 0,
            bottom: -under,
            height: under,
            child: ColoredBox(color: colors.ask),
          ),
        ColoredBox(
          key: const ValueKey('snack-bar'),
          color: colors.ask,
          child: Silk(
            pigment: Pigments.brass,
            flowing: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: FrameTokens.snackPadX,
                vertical: FrameTokens.snackPadY,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: Space.minTarget),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        message,
                        maxLines: snackMaxLines,
                        overflow: TextOverflow.ellipsis,
                        style: FincyType.body.copyWith(color: ink),
                      ),
                    ),
                    if (label != null)
                      _SnackAction(
                        label: label,
                        color: ink,
                        onPressed: () {
                          messenger.hideCurrentSnackBar();
                          onAction?.call();
                        },
                      ),
                    if (showClose)
                      IconButton(
                        tooltip: MaterialLocalizations.of(
                          context,
                        ).closeButtonTooltip,
                        icon: Icon(Icons.close, color: ink),
                        onPressed: messenger.hideCurrentSnackBar,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The underlined word beside a note, in a 48 dp target.
class _SnackAction extends StatelessWidget {
  const _SnackAction({
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    style: TextButton.styleFrom(
      foregroundColor: color,
      minimumSize: const Size(Space.minTarget, Space.minTarget),
    ),
    onPressed: onPressed,
    child: Text(
      label,
      style: FincyType.body.copyWith(
        color: color,
        fontWeight: FontWeight.w500,
        decoration: TextDecoration.underline,
        decorationColor: color,
      ),
    ),
  );
}

/// The island on screen, if any: there is one at a time.
OverlayEntry? _island;

void _hideIsland() {
  _island
    ?..remove()
    ..dispose();
  _island = null;
}

/// Shows [message] in a small brass island dropping from the top of the screen:
/// the note after a payment is sorted. Take [overlay] before any await
/// (`Overlay.of(context, rootOverlay: true)`). A new note or snack replaces it,
/// a swipe up dismisses it, and it goes by itself after the snack's own time.
void showFincyIsland(
  OverlayState overlay,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
  Duration? duration,
}) {
  ScaffoldMessenger.maybeOf(overlay.context)?.hideCurrentSnackBar();
  _hideIsland();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Island(
      message: message,
      actionLabel: actionLabel,
      onAction: onAction,
      duration:
          duration ??
          (actionLabel == null
              ? ShellTokens.snackDuration
              : ShellTokens.snackActionDuration),
      onGone: () {
        if (identical(_island, entry)) _hideIsland();
      },
    ),
  );
  _island = entry;
  overlay.insert(entry);
}

class _Island extends StatefulWidget {
  const _Island({
    required this.message,
    required this.actionLabel,
    required this.onAction,
    required this.duration,
    required this.onGone,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Duration duration;
  final VoidCallback onGone;

  @override
  State<_Island> createState() => _IslandState();
}

class _IslandState extends State<_Island> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.duration, widget.onGone);
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final label = widget.actionLabel;
    final ink = colors.askInk;
    final card = Semantics(
      liveRegion: true,
      container: true,
      explicitChildNodes: true,
      child: Material(
        key: const ValueKey('island'),
        color: colors.ask,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FrameTokens.islandRadius),
          // Without it a dark island is lost on the black page.
          side: BorderSide(color: colors.askLine),
        ),
        child: Silk(
          pigment: Pigments.brass,
          flowing: true,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(
              start: FrameTokens.snackPadX,
              end: Space.s8,
              top: Space.s4,
              bottom: Space.s4,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Space.minTarget),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      widget.message,
                      maxLines: snackMaxLines,
                      overflow: TextOverflow.ellipsis,
                      style: FincyType.p.copyWith(
                        fontWeight: FontWeight.w500,
                        color: ink,
                      ),
                    ),
                  ),
                  if (label == null)
                    const SizedBox(width: Space.s12)
                  else
                    _SnackAction(
                      label: label,
                      color: ink,
                      onPressed: () {
                        widget.onGone();
                        widget.onAction?.call();
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return Positioned(
      top: MediaQuery.viewPaddingOf(context).top + FrameTokens.islandTop,
      left: Space.s16,
      right: Space.s16,
      child: Align(
        alignment: Alignment.topCenter,
        child: TweenAnimationBuilder<double>(
          tween: Tween(
            begin: MediaQuery.disableAnimationsOf(context) ? 1 : 0,
            end: 1,
          ),
          duration: FincyDurations.s,
          curve: FincyCurves.standard,
          builder: (context, t, child) => Opacity(
            opacity: t,
            child: FractionalTranslation(
              translation: Offset(0, t - 1),
              child: child,
            ),
          ),
          child: Dismissible(
            key: const ValueKey('island-swipe'),
            direction: DismissDirection.up,
            onDismissed: (_) => widget.onGone(),
            child: card,
          ),
        ),
      ),
    );
  }
}
