import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/theme/control_tokens.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_motion.dart';
import '../app/theme/fincy_type.dart';
import '../app/theme/frame_tokens.dart';
import '../app/theme/tokens.dart';
import 'fincy_card.dart';
import 'fincy_icon_button.dart';
import 'morph.dart';

/// Opens a Fincy bottom sheet: rises on the spring curve (560 ms, 300 ms
/// back), appears at once under reduced motion, and lifts above the keyboard.
/// With [framed] false the builder draws its own [FincyBottomSheet] (to give
/// it a pinned footer).
Future<T?> showFincyBottomSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  String? title,
  bool framed = true,
}) {
  final reduced = MediaQuery.disableAnimationsOf(context);
  // The sheet lives on the root navigator, above a provider scope nested
  // around the page that opened it: it gets that same scope.
  final scope = context
      .findAncestorWidgetOfExactType<UncontrolledProviderScope>()
      ?.container;
  return showModalBottomSheet<T>(
    context: context,
    // Above the shell and its floating nav bar, whichever tab opened it.
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.fincyColors.bg.withValues(alpha: 0),
    elevation: 0,
    constraints: const BoxConstraints(maxWidth: Sizes.maxContentWidth),
    sheetAnimationStyle: reduced
        ? AnimationStyle.noAnimation
        : const AnimationStyle(
            duration: FincyDurations.sheetOpen,
            curve: FincyCurves.spring,
            reverseDuration: FincyDurations.sheetClose,
            reverseCurve: FincyCurves.accelerate,
          ),
    builder: (context) {
      final sheet = framed
          ? FincyBottomSheet(title: title, child: builder(context))
          : builder(context);
      return scope == null
          ? sheet
          : UncontrolledProviderScope(container: scope, child: sheet);
    },
  );
}

/// Completes once the close animation of a sheet that has just been popped is
/// over (at once when [reduced], the reduced-motion flag read before the sheet
/// opened). A sheet's own future completes when it is popped, while it still
/// slides down: anything that starts motion behind it (a card flying off)
/// waits for this first.
Future<void> sheetClosed({required bool reduced}) => reduced
    ? Future<void>.value()
    : Future<void>.delayed(FincyDurations.sheetClose);

/// Tells the [FincyBottomSheet]s below it how to close when the user swipes
/// one down, in place of popping a route. The payment popup is a plain widget,
/// not a modal route: its frame provides its own close here.
class FincySheetDismiss extends InheritedWidget {
  const FincySheetDismiss({
    super.key,
    required this.onDismiss,
    required super.child,
  });

  final VoidCallback onDismiss;

  static VoidCallback? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<FincySheetDismiss>()
      ?.onDismiss;

  @override
  bool updateShouldNotify(FincySheetDismiss oldWidget) =>
      onDismiss != oldWidget.onDismiss;
}

/// The sheet surface: a card floating clear of the screen edges, rounded all
/// round, with a drag handle, an optional title with a close button, and
/// scrollable content that stays clear of the keyboard and home indicator. It
/// glides to a new height when its content changes. A
/// [pinned] footer stays below the scrolling content, always in view.
///
/// Swipe down always dismisses: from the handle or title, or by pulling down
/// while the content is scrolled to the top. The sheet follows the finger and
/// leaves past a third of its height or on a downward fling, else springs
/// back. [onDismiss] is how it leaves; by default a [FincySheetDismiss] above
/// it, else popping the sheet's route.
class FincyBottomSheet extends StatefulWidget {
  const FincyBottomSheet({
    super.key,
    this.title,
    required this.child,
    this.pinned,
    this.onDismiss,
    this.page,
  });

  /// Which of several contents shows ([child] changes with it): a new one
  /// starts from its top.
  final Object? page;
  final String? title;
  final Widget child;
  final Widget? pinned;
  final VoidCallback? onDismiss;

  @override
  State<FincyBottomSheet> createState() => _FincyBottomSheetState();
}

class _FincyBottomSheetState extends State<FincyBottomSheet>
    with SingleTickerProviderStateMixin {
  // Pixels the sheet is pulled down; unbounded so one value drives both the
  // finger and the animation that follows it.
  late final AnimationController _offset = AnimationController.unbounded(
    vsync: this,
  );
  // Fed by every pointer on the sheet: the speed of a pull that ends in the
  // scroll view, which reports no velocity of its own.
  VelocityTracker _velocity = VelocityTracker.withKind(PointerDeviceKind.touch);
  bool _leaving = false;
  // The last touch was cancelled by the system (not lifted): it answers
  // nothing, so the sheet springs back whatever the pull was.
  bool _cancelled = false;
  // Whether the current drag began on the handle or with the content at the top.
  bool _fromTop = true;

  final _scroll = ScrollController();

  @override
  void didUpdateWidget(FincyBottomSheet old) {
    super.didUpdateWidget(old);
    if (old.page == widget.page || !_scroll.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(0);
    } else {
      _scroll.animateTo(
        0,
        duration: FincyDurations.s,
        curve: FincyCurves.standard,
      );
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _offset.dispose();
    super.dispose();
  }

  void _pull(double dy) {
    if (_leaving) return;
    _offset.value = (_offset.value + dy).clamp(0, double.infinity);
  }

  void _release(double velocity) {
    if (_leaving || _offset.value == 0) return;
    final height = context.size!.height;
    final flung =
        !_cancelled &&
        _fromTop &&
        _offset.value >= SheetDrag.minFlingPull &&
        velocity > SheetDrag.dismissVelocity;
    if (!_cancelled &&
        (_offset.value > height * SheetDrag.dismissFraction || flung)) {
      _leave(height);
    } else {
      _animate(0, FincyDurations.sheetOpen, FincyCurves.spring);
    }
  }

  void _leave(double height) {
    _leaving = true;
    final dismiss =
        widget.onDismiss ??
        FincySheetDismiss.maybeOf(context) ??
        () => Navigator.maybePop(context);
    if (MediaQuery.disableAnimationsOf(context)) return dismiss();
    _animate(
      height,
      FincyDurations.sheetClose,
      FincyCurves.accelerate,
    ).whenComplete(dismiss);
  }

  TickerFuture _animate(double to, Duration duration, Curve curve) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _offset.value = to;
      return TickerFuture.complete();
    }
    return _offset.animateTo(to, duration: duration, curve: curve);
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0) return false;
    // A pull down at the top of the content raises overscroll with the
    // finger's details: the sheet takes the pull.
    if (n is ScrollStartNotification && n.dragDetails != null) {
      _fromTop = n.metrics.pixels <= n.metrics.minScrollExtent;
    } else if (n is ScrollUpdateNotification &&
        n.dragDetails != null &&
        _offset.value > 0 &&
        (n.scrollDelta ?? 0) > 0) {
      // The finger reverses: take the pull back before the content scrolls.
      final back = math.min(n.scrollDelta!, _offset.value);
      _pull(-back);
      Scrollable.of(n.context!).position.correctBy(-back);
    } else if (n is OverscrollNotification &&
        n.dragDetails != null &&
        n.overscroll < 0) {
      _pull(-n.overscroll);
    } else if (n is ScrollEndNotification) {
      _release(_velocity.getVelocity().pixelsPerSecond.dy);
    }
    return false;
  }

  void _close() =>
      (widget.onDismiss ??
      FincySheetDismiss.maybeOf(context) ??
      () => Navigator.maybePop(context))();

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final title = widget.title;
    final pinned = widget.pinned;
    final media = MediaQuery.of(context);
    // The floating card is narrower than the screen: a small phone gets the
    // tighter side padding.
    final side = media.size.width < FrameTokens.narrowWidth
        ? Space.s16
        : Space.screen;
    // The card floats above the home indicator by its own margin; what the
    // indicator needs beyond that is padded inside it.
    final indicator = math.max(
      0.0,
      media.padding.bottom - FrameTokens.sheetMargin,
    );
    return Listener(
      onPointerCancel: (_) => _cancelled = true,
      onPointerDown: (e) {
        _cancelled = false;
        _velocity = VelocityTracker.withKind(e.kind)
          ..addPosition(e.timeStamp, e.position);
      },
      onPointerMove: (e) => _velocity.addPosition(e.timeStamp, e.position),
      child: AnimatedBuilder(
        animation: _offset,
        builder: (context, child) =>
            Transform.translate(offset: Offset(0, _offset.value), child: child),
        child: Padding(
          padding: EdgeInsets.only(
            left: FrameTokens.sheetMargin,
            right: FrameTokens.sheetMargin,
            bottom: FrameTokens.sheetMargin + media.viewInsets.bottom,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: media.size.height * FrameTokens.sheetMaxShare,
            ),
            child: FincyCard(
              radius: FrameTokens.sheetRadius,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(FrameTokens.sheetRadius),
                child: MorphSize(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: indicator),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Outside the scroll view, so a drag on it is always the
                        // sheet's.
                        _grab(colors, title),
                        Flexible(
                          child: NotificationListener<ScrollNotification>(
                            onNotification: _onScroll,
                            child: SingleChildScrollView(
                              controller: _scroll,
                              // Scrollable even when short, so a pull down at
                              // the top always reaches the sheet.
                              physics: const AlwaysScrollableScrollPhysics(
                                parent: ClampingScrollPhysics(),
                              ),
                              padding: EdgeInsets.fromLTRB(
                                side,
                                Space.s12,
                                side,
                                pinned == null ? Space.s24 : Space.s8,
                              ),
                              child: widget.child,
                            ),
                          ),
                        ),
                        if (pinned != null)
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              side,
                              Space.s8,
                              side,
                              Space.s24,
                            ),
                            child: pinned,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The handle and, with a [title], the heading and its close button.
  Widget _grab(FincyColors colors, String? title) => GestureDetector(
    key: const ValueKey('sheet-grab'),
    behavior: HitTestBehavior.opaque,
    onVerticalDragStart: (_) => _fromTop = true,
    onVerticalDragUpdate: (d) => _pull(d.delta.dy),
    onVerticalDragEnd: (d) => _release(d.primaryVelocity ?? 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: FrameTokens.grabTop),
        Center(
          child: ExcludeSemantics(
            child: SizedBox(
              width: FrameTokens.grabWidth,
              height: FrameTokens.grabHeight,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.faint,
                  borderRadius: BorderRadius.circular(Radii.pill),
                ),
              ),
            ),
          ),
        ),
        if (title != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: Space.screen,
              top: Space.s12,
              end: Space.s8,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    // Stops growing where it would push the content off a
                    // small phone.
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: ControlTokens.titleMaxScale,
                      child: Text(
                        title,
                        style: FincyType.heading.copyWith(color: colors.text),
                      ),
                    ),
                  ),
                ),
                FincyIconButton(
                  icon: Icons.close_rounded,
                  label: MaterialLocalizations.of(context).closeButtonTooltip,
                  onPressed: _close,
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
