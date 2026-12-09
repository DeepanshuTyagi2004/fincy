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

/// Lets a button row swipe the top card of a [SwipeDeck] as if it were dragged.
class SwipeDeckController extends ChangeNotifier {
  _DeckHandle? _state;

  /// Animates the top card off to [dir] (respecting `canSwipe`) and awaits
  /// `onSwiped`. Does nothing when no card is left or a swipe is running.
  Future<void> swipe(SwipeDirection dir) =>
      _state?.commit(dir) ?? Future<void>.value();

  /// Cards still in the stack, the top one included.
  int get remaining => _state?.remaining ?? 0;

  void _changed() => notifyListeners();
}

/// What the controller needs from the deck, whatever its card type.
abstract interface class _DeckHandle {
  Future<void> commit(SwipeDirection dir);
  int get remaining;
}

/// A dating-app-style stack (#127): drag the top card right or left, a stamp
/// and tint preview the answer, release past the threshold (or fling) and the
/// card flies off and [onSwiped] runs. The next card waits behind, slightly
/// smaller. Generic over the card: the screen draws it with [cardBuilder].
///
/// Cards the user has swiped are skipped by key, so [items] may keep them or
/// drop them. The card only claims horizontal drags, so a vertical scroll
/// view inside it still scrolls. The top card moves in a slight arc rather
/// than following the finger vertically, which would fight that scrolling.
/// Right wears the silver linked colour with an accent glow; left stays
/// neutral (`text2`), calm rather than an alarm.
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
    this.onEmpty,
    this.controller,
  });

  final List<T> items;
  final Object Function(T item) itemKey;
  final Widget Function(BuildContext context, T item) cardBuilder;
  final Future<void> Function(T item, SwipeDirection dir) onSwiped;
  final String leftLabel;
  final String rightLabel;

  /// False springs the card back and shows [blockedHint].
  final bool Function(T item, SwipeDirection dir)? canSwipe;
  final String Function(T item, SwipeDirection dir)? blockedHint;

  /// Shown when no card is left.
  final Widget Function(BuildContext context)? onEmpty;
  final SwipeDeckController? controller;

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
  String? _hint;
  Timer? _hintTimer;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(vsync: this)
      ..addListener(() {
        setState(
          () =>
              _offset = Offset.lerp(_from, _to, _curve.transform(_anim.value))!,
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

  double _progress(SwipeDirection dir) {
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

  @override
  int get remaining => _visible.length;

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
    _crossed = 0;
    final sign = dir == SwipeDirection.right ? 1.0 : -1.0;
    final away = _arc(sign * _width * SwipeTokens.flyShare);
    if (_reduced()) {
      setState(() => _offset = away);
    } else {
      await _animateTo(away, FincyCurves.emphasized, FincyDurations.m);
    }
    if (!mounted) return;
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
      _busy = false;
      _springBack();
      return;
    }
    if (!mounted) return;
    final key = widget.itemKey(item);
    setState(() {
      if (widget.items.any((i) => widget.itemKey(i) == key)) _done.add(key);
      _offset = Offset.zero;
      _busy = false;
    });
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
    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              _width = box.maxWidth;
              final p = math.max(
                _progress(SwipeDirection.left),
                _progress(SwipeDirection.right),
              );
              return Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.none,
                children: [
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
                  _layer(context, top, isTop: true, offset: _offset, scale: 1),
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
    final colors = context.fincyColors;
    final reduced = _reduced();
    final right = isTop ? _progress(SwipeDirection.right) : 0.0;
    final left = isTop ? _progress(SwipeDirection.left) : 0.0;
    final tilt = reduced || _threshold <= 0 || !isTop
        ? 0.0
        : (_offset.dx / _threshold).clamp(-1.0, 1.0) *
              _radians(SwipeTokens.maxTiltDegrees);
    final blockedRight = isTop && !_allowed(item, SwipeDirection.right);
    final blockedLeft = isTop && !_allowed(item, SwipeDirection.left);
    final maxStamp = _width * SwipeTokens.stampMaxWidthShare;
    final key = widget.itemKey(item);

    return KeyedSubtree(
      key: ValueKey(key),
      child: Semantics(
        container: isTop,
        customSemanticsActions: isTop
            ? {
                CustomSemanticsAction(label: widget.leftLabel): () =>
                    unawaited(commit(SwipeDirection.left)),
                CustomSemanticsAction(label: widget.rightLabel): () =>
                    unawaited(commit(SwipeDirection.right)),
              }
            : const {},
        child: ExcludeSemantics(
          excluding: !isTop,
          child: IgnorePointer(
            ignoring: !isTop,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragStart: isTop ? _onStart : null,
              onHorizontalDragUpdate: isTop ? _onUpdate : null,
              onHorizontalDragEnd: isTop ? _onEnd : null,
              child: Transform.translate(
                offset: offset,
                child: Transform.rotate(
                  key: const ValueKey('swipeDeckTilt'),
                  angle: tilt,
                  child: Transform.scale(
                    scale: scale,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        widget.cardBuilder(context, item),
                        ExcludeSemantics(
                          child: IgnorePointer(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(Radii.card),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  ColoredBox(
                                    color: colors.txn.linked.withValues(
                                      alpha: SwipeTokens.tintAlpha * right,
                                    ),
                                  ),
                                  ColoredBox(
                                    color: colors.text2.withValues(
                                      alpha: SwipeTokens.tintAlpha * left,
                                    ),
                                  ),
                                  _stamp(
                                    context,
                                    widget.rightLabel,
                                    colors.txn.linked,
                                    right,
                                    blockedRight,
                                    maxStamp,
                                    glow: colors.accent,
                                    key: 'swipeDeckStampRight',
                                    alignment: Alignment.topLeft,
                                    tilt: -SwipeTokens.stampTiltDegrees,
                                  ),
                                  _stamp(
                                    context,
                                    widget.leftLabel,
                                    colors.text2,
                                    left,
                                    blockedLeft,
                                    maxStamp,
                                    key: 'swipeDeckStampLeft',
                                    alignment: Alignment.topRight,
                                    tilt: SwipeTokens.stampTiltDegrees,
                                  ),
                                ],
                              ),
                            ),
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
    );
  }

  Widget _stamp(
    BuildContext context,
    String label,
    Color color,
    double progress,
    bool blocked,
    double maxWidth, {
    required String key,
    required Alignment alignment,
    required double tilt,
    Color? glow,
  }) {
    final style = Theme.of(context).textTheme.titleMedium;
    return Align(
      alignment: alignment,
      child: Padding(
        padding: const EdgeInsets.all(Space.s16),
        child: Opacity(
          key: ValueKey(key),
          opacity: progress * (blocked ? SwipeTokens.stampBlocked : 1),
          child: Transform.rotate(
            angle: _radians(tilt),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(Radii.small),
                  border: Border.all(
                    color: color,
                    width: SwipeTokens.stampBorder,
                  ),
                  boxShadow: glow == null
                      ? null
                      : [
                          BoxShadow(
                            color: glow.withValues(
                              alpha: SwipeTokens.stampGlowAlpha,
                            ),
                            blurRadius: SwipeTokens.stampGlowBlur,
                          ),
                        ],
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Space.s12,
                    vertical: Space.s4,
                  ),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: style?.copyWith(color: color),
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
