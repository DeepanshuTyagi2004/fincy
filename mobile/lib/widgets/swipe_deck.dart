import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_motion.dart';
import '../app/theme/swipe_tokens.dart';
import '../app/theme/tokens.dart';

enum SwipeDirection { left, right }

/// Colour of the right-swipe preview: the silver linked look, or the theme
/// accent (a category answer).
enum SwipeTone { linked, accent }

/// Lets a button row swipe the top card of a [SwipeDeck] as if it were dragged.
class SwipeDeckController extends ChangeNotifier {
  _DeckHandle? _state;

  /// Animates the top card off to [dir] (respecting `canSwipe`) and awaits
  /// `onSwiped`. Does nothing when no card is left or a swipe is running.
  Future<void> swipe(SwipeDirection dir) =>
      _state?.commit(dir) ?? Future<void>.value();

  /// Cards still in the stack, the top one included.
  int get remaining => _state?.remaining ?? 0;

  /// The key of the item being answered: its flight began and [SwipeDeck.items]
  /// still holds it; null otherwise.
  Object? get leavingKey => _state?.leavingKey;

  /// The card of [items] to size the deck by: the first one that is not
  /// being answered (its flight began and it has not left [items] yet), else
  /// the first. Pure in [items], so a host that reads it while it builds
  /// never sees the deck's older list. Read it when
  /// [SwipeDeck.onShownChanged] fires too.
  T shownOf<T>(List<T> items, Object Function(T item) itemKey) =>
      items.firstWhere(
        (i) => itemKey(i) != leavingKey,
        orElse: () => items.first,
      );

  void _changed() => notifyListeners();
}

/// What the controller needs from the deck, whatever its card type.
abstract interface class _DeckHandle {
  Future<void> commit(SwipeDirection dir);
  int get remaining;
  Object? get leavingKey;
}

/// A dating-app-style stack (#127, #129): drag the top card right or left,
/// the space it uncovers previews the answer (a ring, icon and label on the
/// side it came from) and a glow runs down the edge it moves away from;
/// nothing is drawn on the card. Release past the threshold (or fling) and the
/// card flies off and [onSwiped] runs. The next card waits behind, slightly
/// smaller. Generic over the card: the screen draws it with [cardBuilder].
///
/// Cards the user has swiped are skipped by key, so [items] may keep them or
/// drop them. The card only claims horizontal drags, so a vertical scroll
/// view inside it still scrolls. The top card moves in a slight arc rather
/// than following the finger vertically, which would fight that scrolling.
/// Right wears the silver linked colour with an accent glow; left stays
/// neutral (`text2`), calm rather than an alarm. A blocked side shows dimmed
/// and never locks.
class SwipeDeck<T> extends StatefulWidget {
  const SwipeDeck({
    super.key,
    required this.items,
    required this.itemKey,
    required this.cardBuilder,
    required this.onSwiped,
    required this.leftLabel,
    required this.rightLabel,
    this.canSwipe,
    this.blockedHint,
    this.onBlockedAction,
    this.onEmpty,
    this.controller,
    this.onShownChanged,
    this.rightIcon,
    this.leftIcon,
    this.rightSubLabel,
    this.leftSubLabel,
    this.rightLabelOf,
    this.rightIconOf,
    this.rightTone = SwipeTone.linked,
  });

  final List<T> items;
  final Object Function(T item) itemKey;
  final Widget Function(BuildContext context, T item) cardBuilder;
  final Future<void> Function(T item, SwipeDirection dir) onSwiped;
  final String leftLabel;
  final String rightLabel;

  /// False springs the card back and shows [blockedHint].
  final bool Function(T item, SwipeDirection dir)? canSwipe;

  /// The hint for a blocked swipe; null shows none.
  final String? Function(T item, SwipeDirection dir)? blockedHint;

  /// What a screen-reader action does instead of the blocked hint when the
  /// swipe it names is blocked (a card with no guess flips to its choices).
  final void Function(T item, SwipeDirection dir)? onBlockedAction;

  /// Shown when no card is left.
  final Widget Function(BuildContext context)? onEmpty;
  final SwipeDeckController? controller;

  /// Called when [SwipeDeckController.shownOf] may change because of a swipe: a
  /// flight starts, the answered card is hidden, or a failed save brings it
  /// back. A host that sizes the deck by the card on show rebuilds here, so
  /// the deck resizes with the flight instead of after the write.
  final VoidCallback? onShownChanged;

  /// Icons in the preview rings; default link (right) and close (left).
  final IconData? rightIcon;
  final IconData? leftIcon;

  /// Small line under the preview label, for the top card; none by default.
  final String Function(T item)? rightSubLabel;
  final String Function(T item)? leftSubLabel;

  /// Per-card right label and icon; they win over [rightLabel] and
  /// [rightIcon] for the preview and the screen-reader action.
  final String Function(T item)? rightLabelOf;
  final IconData Function(T item)? rightIconOf;

  /// Colour of the right preview ring, fill, glow and edge.
  final SwipeTone rightTone;

  @override
  State<SwipeDeck<T>> createState() => _SwipeDeckState<T>();
}

class _SwipeDeckState<T> extends State<SwipeDeck<T>>
    with SingleTickerProviderStateMixin
    implements _DeckHandle {
  final _done = <Object>{};
  late final AnimationController _anim;
  Offset _offset = Offset.zero;
  Offset _from = Offset.zero;
  Offset _to = Offset.zero;
  Curve _curve = Curves.linear;
  double _width = 0;
  int _crossed = 0;
  bool _busy = false;

  /// Reduced motion: the card fades out where it is instead of flying off.
  bool _fading = false;
  SwipeDirection? _flying;

  /// The flight began near rest: the preview ramps with the card's travel
  /// instead of showing at full strength at once.
  bool _fromRest = false;
  String? _hint;
  Timer? _hintTimer;

  @override
  void initState() {
    super.initState();
    // `preserve`: under reduced motion a normal controller runs 20 times
    // faster, which would swallow the fade (and a flight) that answers show.
    _anim =
        AnimationController(
          vsync: this,
          animationBehavior: AnimationBehavior.preserve,
        )..addListener(() {
          setState(
            () => _offset = Offset.lerp(
              _from,
              _to,
              _curve.transform(_anim.value),
            )!,
          );
        });
    widget.controller?._state = this;
  }

  @override
  void didUpdateWidget(SwipeDeck<T> old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      if (old.controller?._state == this) old.controller!._state = null;
      widget.controller?._state = this;
    }
    final keys = widget.items.map(widget.itemKey).toSet();
    _done.removeWhere((k) => !keys.contains(k));
    if (!keys.contains(leavingKey)) leavingKey = null;
    widget.controller?._changed();
  }

  @override
  void dispose() {
    if (widget.controller?._state == this) widget.controller!._state = null;
    _hintTimer?.cancel();
    _anim.dispose();
    super.dispose();
  }

  List<T> get _visible => [
    for (final i in widget.items)
      if (!_done.contains(widget.itemKey(i))) i,
  ];

  double get _threshold => _width * SwipeTokens.thresholdShare;

  bool _reduced() => MediaQuery.disableAnimationsOf(context);

  bool _allowed(T item, SwipeDirection dir) =>
      widget.canSwipe?.call(item, dir) ?? true;

  Offset _arc(double dx) => Offset(dx, -dx.abs() * SwipeTokens.arcShare);

  /// Drag progress toward [dir], 0 to 1; a swipe the controller or a fling
  /// commits counts as full while the card flies off.
  double _progress(SwipeDirection dir) {
    if (_flying == dir && !_fromRest) return 1;
    if (_threshold <= 0) return 0;
    final side = dir == SwipeDirection.right ? _offset.dx : -_offset.dx;
    return (side / _threshold).clamp(0.0, 1.0);
  }

  void _onStart(DragStartDetails _) {
    if (_busy) return;
    _anim.stop();
    _crossed = 0;
  }

  void _onUpdate(DragUpdateDetails d) {
    if (_busy) return;
    final dx = _offset.dx + d.delta.dx;
    setState(() => _offset = _arc(dx));
    final side = dx >= _threshold
        ? 1
        : dx <= -_threshold
        ? -1
        : 0;
    if (side != 0 && side != _crossed) {
      final top = _visible.first;
      final dir = side > 0 ? SwipeDirection.right : SwipeDirection.left;
      if (_allowed(top, dir)) HapticFeedback.lightImpact();
    }
    _crossed = side;
  }

  void _onEnd(DragEndDetails d) {
    if (_busy) return;
    final dx = _offset.dx;
    final v = d.primaryVelocity ?? 0;
    SwipeDirection? dir;
    if (dx.abs() >= _threshold) {
      dir = dx > 0 ? SwipeDirection.right : SwipeDirection.left;
    } else if (v.abs() >= SwipeTokens.flingVelocity && v * dx >= 0) {
      dir = v > 0 ? SwipeDirection.right : SwipeDirection.left;
    }
    if (dir == null) {
      _springBack();
    } else {
      unawaited(commit(dir));
    }
  }

  void _springBack() {
    _crossed = 0;
    _flying = null;
    _fading = false;
    if (_reduced()) {
      setState(() => _offset = Offset.zero);
      return;
    }
    _animateTo(Offset.zero, FincyCurves.overshoot, FincyDurations.s);
  }

  Future<void> _animateTo(Offset to, Curve curve, Duration d) {
    _from = _offset;
    _to = to;
    _curve = curve;
    _anim.duration = d;
    return _anim.forward(from: 0);
  }

  void _showHint(T item, SwipeDirection dir) {
    final hint = widget.blockedHint?.call(item, dir);
    if (hint == null) return;
    _hintTimer?.cancel();
    setState(() => _hint = hint);
    _hintTimer = Timer(SwipeTokens.hintHold, () {
      if (mounted) setState(() => _hint = null);
    });
  }

  /// A screen-reader action: a blocked one runs [onBlockedAction] when given.
  void _readerSwipe(T item, SwipeDirection dir) {
    final blocked = widget.onBlockedAction;
    if (blocked != null && !_allowed(item, dir)) {
      blocked(item, dir);
      return;
    }
    unawaited(commit(dir));
  }

  @override
  int get remaining => _visible.length;

  /// The item being answered: set when its flight starts, cleared when a
  /// failed save brings it back or [SwipeDeck.items] no longer holds it.
  @override
  Object? leavingKey;

  @override
  Future<void> commit(SwipeDirection dir) async {
    final visible = _visible;
    if (_busy || visible.isEmpty) return;
    final item = visible.first;
    if (!_allowed(item, dir)) {
      _showHint(item, dir);
      _springBack();
      return;
    }
    _busy = true;
    leavingKey = widget.itemKey(item);
    _crossed = 0;
    _fromRest = !_reduced() && _offset.dx.abs() < _threshold;
    setState(() => _flying = dir);
    widget.onShownChanged?.call();
    final sign = dir == SwipeDirection.right ? 1.0 : -1.0;
    final away = _arc(sign * _width * SwipeTokens.flyShare);
    if (_reduced()) {
      // No travel under reduced motion, but the answer is still seen: the
      // preview shows and the card fades out, so a button answers like a drag.
      _fading = true;
      await _animateTo(_offset, Curves.linear, FincyDurations.s);
    } else {
      await (_fromRest
          ? _animateTo(
              away,
              SwipeTokens.restFlightCurve,
              SwipeTokens.restFlight,
            )
          : _animateTo(away, FincyCurves.emphasized, FincyDurations.m));
    }
    if (!mounted) return;
    // The flight is over: hide the answered card and rest the stack in this
    // frame, so the next card never draws at the fly-away offset. The deck
    // stays busy until the save is done.
    final key = widget.itemKey(item);
    final landed = _offset;
    setState(() {
      if (widget.items.any((i) => widget.itemKey(i) == key)) {
        _done.add(key);
      } else {
        leavingKey = null;
      }
      _offset = Offset.zero;
      _flying = null;
      _fading = false;
    });
    widget.onShownChanged?.call();
    try {
      await widget.onSwiped(item, dir);
    } catch (e, st) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: e,
          stack: st,
          library: 'swipe deck',
          context: ErrorDescription('while saving a swipe'),
        ),
      );
      if (!mounted) return;
      // The card comes back where it flew to and springs into place.
      setState(() {
        _done.remove(key);
        leavingKey = null;
        _offset = landed;
        _busy = false;
      });
      _springBack();
      widget.onShownChanged?.call();
      return;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    widget.controller?._changed();
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    if (visible.isEmpty) {
      return widget.onEmpty?.call(context) ?? const SizedBox.shrink();
    }
    final colors = context.fincyColors;
    final top = visible.first;
    final labelStyle = Theme.of(context).textTheme.labelMedium;
    final right = _progress(SwipeDirection.right);
    final left = _progress(SwipeDirection.left);
    final blockedRight = !_allowed(top, SwipeDirection.right);
    final blockedLeft = !_allowed(top, SwipeDirection.left);
    return Stack(
      fit: StackFit.expand,
      children: [
        Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  _width = box.maxWidth;
                  final p = math.max(left, right);
                  return Stack(
                    fit: StackFit.expand,
                    clipBehavior: Clip.none,
                    children: [
                      _side(
                        context,
                        key: 'swipeDeckPreviewRight',
                        alignment: Alignment.centerLeft,
                        label:
                            widget.rightLabelOf?.call(top) ?? widget.rightLabel,
                        sub: widget.rightSubLabel?.call(top),
                        icon:
                            widget.rightIconOf?.call(top) ??
                            widget.rightIcon ??
                            Icons.link_rounded,
                        progress: right,
                        blocked: blockedRight,
                        club: true,
                      ),
                      _side(
                        context,
                        key: 'swipeDeckPreviewLeft',
                        alignment: Alignment.centerRight,
                        label: widget.leftLabel,
                        sub: widget.leftSubLabel?.call(top),
                        icon: widget.leftIcon ?? Icons.close_rounded,
                        progress: left,
                        blocked: blockedLeft,
                        club: false,
                      ),
                      if (visible.length > 1)
                        _layer(
                          context,
                          visible[1],
                          isTop: false,
                          offset: Offset(0, SwipeTokens.behindDrop * (1 - p)),
                          scale:
                              SwipeTokens.behindScale +
                              (1 - SwipeTokens.behindScale) * p,
                        ),
                      _layer(
                        context,
                        top,
                        isTop: true,
                        offset: _offset,
                        scale: 1,
                      ),
                    ],
                  );
                },
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Space.minTarget),
              child: Center(
                child: _hint == null
                    ? null
                    : Semantics(
                        liveRegion: true,
                        child: Text(
                          _hint!,
                          textAlign: TextAlign.center,
                          style: labelStyle?.copyWith(color: colors.text2),
                        ),
                      ),
              ),
            ),
          ],
        ),
        _edge(
          key: 'swipeDeckGlowLeft',
          alignment: Alignment.centerLeft,
          strength: right * (blockedRight ? SwipeTokens.blockedGlow : 1),
          colors: [
            colors.accent.withValues(alpha: SwipeTokens.edgeAccentAlpha),
            _rightColor(colors).withValues(
              alpha: widget.rightTone == SwipeTone.accent
                  ? SwipeTokens.edgeAccentMidAlpha
                  : SwipeTokens.edgeSilverAlpha,
            ),
            _rightColor(colors).withValues(alpha: 0),
          ],
          toward: Alignment.centerRight,
        ),
        _edge(
          key: 'swipeDeckGlowRight',
          alignment: Alignment.centerRight,
          strength: left * (blockedLeft ? SwipeTokens.blockedGlow : 1),
          colors: [
            colors.text3.withValues(alpha: SwipeTokens.edgeGreyAlpha),
            colors.text3.withValues(alpha: SwipeTokens.edgeGreyMidAlpha),
            colors.text3.withValues(alpha: 0),
          ],
          toward: Alignment.centerLeft,
        ),
      ],
    );
  }

  /// The colour of the right preview and its glow, by [SwipeDeck.rightTone].
  Color _rightColor(FincyColors colors) =>
      widget.rightTone == SwipeTone.accent ? colors.accent : colors.txn.linked;

  /// The glow strip down the edge the card moves away from.
  Widget _edge({
    required String key,
    required Alignment alignment,
    required double strength,
    required List<Color> colors,
    required Alignment toward,
  }) {
    return Align(
      alignment: alignment,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: Opacity(
            key: ValueKey(key),
            opacity: strength,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: alignment,
                  end: toward,
                  colors: colors,
                  stops: const [0, SwipeTokens.edgeMidStop, 1],
                ),
              ),
              child: const SizedBox(
                width: SwipeTokens.edgeWidth,
                height: double.infinity,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The preview of one swipe, in the space the card uncovers on the other
  /// side: a ring with an icon, the label, an optional sub-label.
  Widget _side(
    BuildContext context, {
    required String key,
    required Alignment alignment,
    required String label,
    required String? sub,
    required IconData icon,
    required double progress,
    required bool blocked,
    required bool club,
  }) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final color = club ? _rightColor(colors) : colors.text2;
    final locked = progress >= 1 && !blocked;
    return Align(
      alignment: alignment,
      child: FractionallySizedBox(
        widthFactor: SwipeTokens.sideWidthShare,
        child: IgnorePointer(
          child: ExcludeSemantics(
            child: Opacity(
              key: ValueKey(key),
              opacity: progress * (blocked ? SwipeTokens.blockedPreview : 1),
              child: LayoutBuilder(
                builder: (context, box) => FittedBox(
                  // Large text wraps first, then the whole preview shrinks
                  // rather than overflow a short deck.
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: box.maxWidth,
                    child: Padding(
                      padding: const EdgeInsets.all(Space.s8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Transform.scale(
                            key: ValueKey('${key}Ring'),
                            scale: locked ? SwipeTokens.lockScale : 1,
                            child: Container(
                              width: SwipeTokens.ringSize,
                              height: SwipeTokens.ringSize,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: color.withValues(
                                  alpha: club
                                      ? SwipeTokens.clubFillAlpha
                                      : SwipeTokens.keepFillAlpha,
                                ),
                                border: Border.all(
                                  color: color.withValues(
                                    alpha: club
                                        ? SwipeTokens.clubLineAlpha
                                        : SwipeTokens.keepLineAlpha,
                                  ),
                                  width: SwipeTokens.ringBorder,
                                ),
                                boxShadow: club
                                    ? [
                                        BoxShadow(
                                          color: colors.accent.withValues(
                                            alpha: locked
                                                ? SwipeTokens
                                                      .ringGlowLockedAlpha
                                                : SwipeTokens.ringGlowAlpha,
                                          ),
                                          blurRadius: locked
                                              ? SwipeTokens.ringGlowLockedBlur
                                              : SwipeTokens.ringGlowBlur,
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Icon(
                                icon,
                                color: color,
                                size: SwipeTokens.iconSize,
                              ),
                            ),
                          ),
                          const SizedBox(height: Space.s8),
                          Text(
                            label,
                            textAlign: TextAlign.center,
                            style: text.labelLarge?.copyWith(
                              color: color,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (sub != null)
                            Text(
                              sub,
                              textAlign: TextAlign.center,
                              style: text.bodySmall?.copyWith(
                                color: colors.text3,
                              ),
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
      ),
    );
  }

  /// One card of the stack. The top and the behind card share one widget
  /// structure so a card keeps its state when it moves up to the top.
  Widget _layer(
    BuildContext context,
    T item, {
    required bool isTop,
    required Offset offset,
    required double scale,
  }) {
    final reduced = _reduced();
    final tilt = reduced || _threshold <= 0 || !isTop
        ? 0.0
        : (_offset.dx / _threshold).clamp(-1.0, 1.0) *
              _radians(SwipeTokens.maxTiltDegrees);
    final key = widget.itemKey(item);

    return KeyedSubtree(
      key: ValueKey(key),
      child: Semantics(
        container: isTop,
        customSemanticsActions: isTop
            ? {
                CustomSemanticsAction(label: widget.leftLabel): () =>
                    _readerSwipe(item, SwipeDirection.left),
                CustomSemanticsAction(
                  label: widget.rightLabelOf?.call(item) ?? widget.rightLabel,
                ): () =>
                    _readerSwipe(item, SwipeDirection.right),
              }
            : const {},
        child: ExcludeSemantics(
          excluding: !isTop,
          child: IgnorePointer(
            // The top card takes no touches while it flies: a second tap
            // would otherwise queue a second answer.
            ignoring: !isTop || _busy,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragStart: isTop ? _onStart : null,
              onHorizontalDragUpdate: isTop ? _onUpdate : null,
              onHorizontalDragEnd: isTop ? _onEnd : null,
              child: Opacity(
                opacity: isTop && _fading ? 1 - _anim.value : 1,
                child: Transform.translate(
                  offset: offset,
                  child: Transform.rotate(
                    key: const ValueKey('swipeDeckTilt'),
                    angle: tilt,
                    child: Transform.scale(
                      scale: scale,
                      child: widget.cardBuilder(context, item),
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
}

double _radians(double degrees) => degrees * math.pi / 180;
