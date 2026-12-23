import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/flight_curve.dart';
import '../app/theme/fincy_motion.dart';
import '../app/theme/swipe_tokens.dart';
import '../app/theme/tokens.dart';
import 'deck_height.dart';

enum SwipeDirection { left, right }

/// Colour of the right-swipe preview: the silver linked look, or the theme
/// accent (a category answer). [plain] is the Mono stack: ink previews, no
/// edge glow and no ring glow.
enum SwipeTone { linked, accent, plain }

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
  T shownOf<T>(List<T> items, Object Function(T item) itemKey) => items
      .firstWhere((i) => itemKey(i) != leavingKey, orElse: () => items.first);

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
    this.onHintChanged,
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

  /// Called with true when a blocked-swipe hint appears under the cards and
  /// with false when it goes. Given, the deck has a hint row only while a
  /// hint shows, and the host that sizes the deck (Home's decks) makes
  /// [Space.minTarget] of room for it while true (`DeckHeight.footer`), so no
  /// empty row sits under the cards. Without it the deck always keeps the
  /// row, so a hint never resizes the cards of a deck that fills its space.
  /// A deck disposed while its hint shows reports false after that frame,
  /// so the host must check it is still mounted.
  final ValueChanged<bool>? onHintChanged;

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

  /// Where the top card is. A notifier, not widget state: a drag or a flight
  /// moves the card every frame, and only the transforms and previews listen,
  /// so the card subtree is never rebuilt for it.
  final _pos = ValueNotifier<Offset>(Offset.zero);
  late Listenable _tick;
  DeckLag? _lag;
  Offset get _offset => _pos.value;
  set _offset(Offset v) => _pos.value = v;
  Offset _from = Offset.zero;
  Offset _to = Offset.zero;
  Curve _curve = Curves.linear;
  double _width = 0;

  /// The height of the card area (the deck minus the hint slot), as laid out
  /// last, and the height the card in flight had when its flight began. A
  /// leaving card keeps its own size while the deck retargets (see
  /// [DeckHeight]), so its edge does not jump to the next card's height.
  double _area = 0;
  double _restHeight = 0;
  int _crossed = 0;
  bool _busy = false;

  /// The last touch was cancelled by the system (not lifted): it answers
  /// nothing, so the card springs back whatever the drag was.
  bool _cancelled = false;

  /// Reduced motion: the card fades out where it is instead of flying off.
  bool _fading = false;
  SwipeDirection? _flying;

  String? _hint;
  Timer? _hintTimer;

  @override
  void initState() {
    super.initState();
    // `preserve`: under reduced motion a normal controller runs 20 times
    // faster, which would swallow the fade (and a flight) that answers show.
    _anim =
        AnimationController.unbounded(
          vsync: this,
          animationBehavior: AnimationBehavior.preserve,
        )..addListener(() {
          // A spring carried away from rest by a fast release runs below 0.
          final v = _anim.value;
          final t = v < 0 || v > 1 ? v : _curve.transform(v);
          _offset = Offset.lerp(_from, _to, t)!;
        });
    widget.controller?._state = this;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final lag = DeckHeight.lagOf(context);
    _lag = lag;
    _tick = Listenable.merge([_pos, _anim, if (lag != null) lag.ticks]);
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
    // A hint was showing: tell the host it is gone, after this frame (the
    // tree is locked while it disposes), so no room is left open for it.
    final hintGone = widget.onHintChanged;
    if (_hint != null && hintGone != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => hintGone(false));
    }
    _anim.dispose();
    _pos.dispose();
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

  /// Drag progress toward [dir], 0 to 1. It follows the card's travel in a
  /// flight too, so a fling from a short drag ramps the preview up instead of
  /// jumping to full. Under reduced motion the card only fades, so the
  /// preview of its answer shows in full.
  double _progress(SwipeDirection dir) {
    if (_fading && _flying == dir) return 1;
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
    _offset = _arc(dx);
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
    if (_cancelled) return _springBack();
    SwipeDirection? dir;
    if (dx.abs() >= _threshold) {
      dir = dx > 0 ? SwipeDirection.right : SwipeDirection.left;
    } else if (v.abs() >= SwipeTokens.flingVelocity && v * dx >= 0) {
      dir = v > 0 ? SwipeDirection.right : SwipeDirection.left;
    }
    if (dir == null) {
      _springBack(v);
    } else {
      unawaited(_commit(dir, v));
    }
  }

  /// Springs the card back to rest, carrying the release [velocity] (dp per
  /// second, signed) so it does not pause where it was let go.
  void _springBack([double velocity = 0]) {
    _crossed = 0;
    _fading = false;
    _flying = null;
    if (_reduced()) {
      _offset = Offset.zero;
      return;
    }
    final distance = _offset.dx.abs();
    final spring = SpringDescription.withDampingRatio(
      mass: 1,
      stiffness: SwipeTokens.springStiffness,
      ratio: SwipeTokens.springDamping,
    );
    // Speed toward rest (negative: away), capped at omega times the distance:
    // a critically damped spring let go faster than that would swing past
    // rest and show the opposite preview and tilt.
    final omega = math.sqrt(spring.stiffness / spring.mass);
    final toward = distance == 0
        ? 0.0
        : math.min(-velocity * _offset.dx.sign, omega * distance);
    // The simulation runs 0 (let go) to 1 (rest), so the speed is in "whole
    // trips" per second.
    final tripsPerSecond = distance == 0 ? 0.0 : toward / distance;
    _from = _offset;
    _to = Offset.zero;
    _curve = Curves.linear;
    _anim.value = 0;
    // A spring stops within its tolerance of rest, not exactly on it; an
    // interrupted one (a new drag) never completes, so never snaps.
    unawaited(
      _anim
          .animateWith(SpringSimulation(spring, 0, 1, tripsPerSecond))
          .then((_) => _offset = Offset.zero),
    );
  }

  /// The flight to [awayDx] of a card let go at [speed] dp per second toward
  /// it: it carries on at that speed and eases to a stop. The time is
  /// [SwipeTokens.flightSpan] times distance / speed, kept within the flight
  /// bounds; the curve's start slope absorbs the clamp.
  Future<void> _carryOn(double awayDx, double speed, Offset away) {
    final travel = (awayDx - _offset.dx).abs();
    final seconds = speed <= 0
        ? SwipeTokens.maxFlight.inMicroseconds / Duration.microsecondsPerSecond
        : SwipeTokens.flightSpan * travel / speed;
    var flight = Duration(
      microseconds: (seconds * Duration.microsecondsPerSecond).round(),
    );
    if (flight < SwipeTokens.minFlight) flight = SwipeTokens.minFlight;
    if (flight > SwipeTokens.maxFlight) flight = SwipeTokens.maxFlight;
    final start =
        speed *
        flight.inMicroseconds /
        Duration.microsecondsPerSecond /
        math.max(travel, 1);
    return _animateTo(away, FlightCurve(start), flight);
  }

  Future<void> _animateTo(Offset to, Curve curve, Duration d) {
    _from = _offset;
    _to = to;
    _curve = curve;
    _anim.value = 0;
    return _anim.animateTo(1, duration: d);
  }

  void _showHint(T item, SwipeDirection dir) {
    final hint = widget.blockedHint?.call(item, dir);
    if (hint == null) return;
    _hintTimer?.cancel();
    if (_hint == null) widget.onHintChanged?.call(true);
    setState(() => _hint = hint);
    _hintTimer = Timer(SwipeTokens.hintHold, () {
      if (!mounted) return;
      setState(() => _hint = null);
      widget.onHintChanged?.call(false);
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
  Future<void> commit(SwipeDirection dir) => _commit(dir, 0);

  /// The flight of a drag that ended at [velocity] (dp per second, signed).
  /// A fling carries on at that speed; a slow release or a button starts
  /// gently, so the card never jumps off.
  Future<void> _commit(SwipeDirection dir, double velocity) async {
    final visible = _visible;
    if (_busy || visible.isEmpty) return;
    final item = visible.first;
    if (!_allowed(item, dir)) {
      _showHint(item, dir);
      _springBack(velocity);
      return;
    }
    _busy = true;
    _restHeight = math.max(0.0, _area + (_lag?.value ?? 0));
    leavingKey = widget.itemKey(item);
    _crossed = 0;
    final sign = dir == SwipeDirection.right ? 1.0 : -1.0;
    final speed = velocity * sign;
    final fromRest = _offset.dx.abs() < _threshold;
    setState(() => _flying = dir);
    widget.onShownChanged?.call();
    final away = _arc(sign * _width * SwipeTokens.flyShare);
    if (_reduced()) {
      // No travel under reduced motion, but the answer is still seen: the
      // preview shows and the card fades out, so a button answers like a drag.
      _fading = true;
      await _animateTo(_offset, Curves.linear, FincyDurations.s);
    } else {
      if (fromRest && speed < SwipeTokens.flingVelocity) {
        // A button: no finger to carry on from, so start gently.
        await _animateTo(
          away,
          SwipeTokens.restFlightCurve,
          SwipeTokens.restFlight,
        );
      } else if (speed >= 0) {
        // The finger was moving the way the card goes: carry on from there.
        await _carryOn(away.dx, speed, away);
      } else {
        // Let go while moving back: ease up from a stop.
        await _animateTo(
          away,
          SwipeTokens.restFlightCurve,
          SwipeTokens.dragFlight,
        );
      }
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
      _fading = false;
      _flying = null;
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
    final blockedRight = !_allowed(top, SwipeDirection.right);
    final blockedLeft = !_allowed(top, SwipeDirection.left);
    final rightStrip = _strip(
      alignment: Alignment.centerLeft,
      toward: Alignment.centerRight,
      colors: [
        colors.accent.withValues(alpha: SwipeTokens.edgeAccentAlpha),
        _rightColor(colors).withValues(
          alpha: widget.rightTone == SwipeTone.accent
              ? SwipeTokens.edgeAccentMidAlpha
              : SwipeTokens.edgeSilverAlpha,
        ),
        _rightColor(colors).withValues(alpha: 0),
      ],
    );
    final leftStrip = _strip(
      alignment: Alignment.centerRight,
      toward: Alignment.centerLeft,
      colors: [
        colors.text3.withValues(alpha: SwipeTokens.edgeGreyAlpha),
        colors.text3.withValues(alpha: SwipeTokens.edgeGreyMidAlpha),
        colors.text3.withValues(alpha: 0),
      ],
    );
    final deck = Stack(
      fit: StackFit.expand,
      children: [
        Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  _width = box.maxWidth;
                  _area = box.maxHeight;
                  // Built once per rebuild, not per frame: the cards are the
                  // children of the animated transforms below.
                  final topCard = _card(context, top);
                  final behindCard = visible.length > 1
                      ? _card(context, visible[1])
                      : null;
                  final topActions = _actions(top);
                  final rightLabel =
                      widget.rightLabelOf?.call(top) ?? widget.rightLabel;
                  final rightSub = widget.rightSubLabel?.call(top);
                  final rightIcon =
                      widget.rightIconOf?.call(top) ??
                      widget.rightIcon ??
                      Icons.link_rounded;
                  final leftSub = widget.leftSubLabel?.call(top);
                  final leftIcon = widget.leftIcon ?? Icons.close_rounded;
                  // The previews are built once too: per frame only their
                  // opacity (and the ring's lock scale) changes.
                  final rightPreview = _preview(
                    context,
                    key: 'swipeDeckPreviewRight',
                    label: rightLabel,
                    sub: rightSub,
                    icon: rightIcon,
                    blocked: blockedRight,
                    club: true,
                  );
                  final leftPreview = _preview(
                    context,
                    key: 'swipeDeckPreviewLeft',
                    label: widget.leftLabel,
                    sub: leftSub,
                    icon: leftIcon,
                    blocked: blockedLeft,
                    club: false,
                  );
                  return AnimatedBuilder(
                    animation: _tick,
                    builder: (context, _) {
                      final right = _progress(SwipeDirection.right);
                      final left = _progress(SwipeDirection.left);
                      final p = math.max(left, right);
                      // A resting card is as tall as the box around the deck
                      // is now; the card in flight keeps the height it had.
                      final resting = math.max(0.0, _area + _lagNow);
                      return Stack(
                        fit: StackFit.expand,
                        clipBehavior: Clip.none,
                        children: [
                          _side(
                            key: 'swipeDeckPreviewRight',
                            alignment: Alignment.centerLeft,
                            progress: right,
                            blocked: blockedRight,
                            content: rightPreview,
                          ),
                          _side(
                            key: 'swipeDeckPreviewLeft',
                            alignment: Alignment.centerRight,
                            progress: left,
                            blocked: blockedLeft,
                            content: leftPreview,
                          ),
                          if (behindCard != null)
                            _layer(
                              visible[1],
                              behindCard,
                              isTop: false,
                              offset: Offset(
                                0,
                                SwipeTokens.behindDrop * (1 - p),
                              ),
                              scale:
                                  SwipeTokens.behindScale +
                                  (1 - SwipeTokens.behindScale) * p,
                              height: resting,
                            ),
                          _layer(
                            top,
                            topCard,
                            isTop: true,
                            offset: _offset,
                            scale: 1,
                            height: _flying == null ? resting : _restHeight,
                            actions: topActions,
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
            // A host that makes room for the hint gets the row only while
            // one shows: no empty row under the cards.
            if (_hint != null || widget.onHintChanged == null)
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
        AnimatedBuilder(
          animation: _tick,
          builder: (context, _) {
            final right = _progress(SwipeDirection.right);
            final left = _progress(SwipeDirection.left);
            return Stack(
              fit: StackFit.expand,
              children: [
                if (widget.rightTone != SwipeTone.plain) ...[
                  _edge(
                    key: 'swipeDeckGlowLeft',
                    alignment: Alignment.centerLeft,
                    strength:
                        right * (blockedRight ? SwipeTokens.blockedGlow : 1),
                    strip: rightStrip,
                  ),
                  _edge(
                    key: 'swipeDeckGlowRight',
                    alignment: Alignment.centerRight,
                    strength:
                        left * (blockedLeft ? SwipeTokens.blockedGlow : 1),
                    strip: leftStrip,
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
    // Its own layer: a drag, a flight or a spring-back repaints the deck,
    // never the page around it (all of Home without this boundary).
    return RepaintBoundary(child: deck);
  }

  /// The glow strips down the edges, built once per rebuild of the deck (not
  /// per frame) and cached as their own layers: while the card moves only
  /// their opacity changes.
  Widget _strip({
    required Alignment alignment,
    required Alignment toward,
    required List<Color> colors,
  }) => RepaintBoundary(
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
  );

  /// The colour of the right preview and its glow, by [SwipeDeck.rightTone].
  Color _rightColor(FincyColors colors) => switch (widget.rightTone) {
    SwipeTone.linked => colors.txn.linked,
    SwipeTone.accent => colors.accent,
    SwipeTone.plain => colors.text,
  };

  /// The glow strip down the edge the card moves away from: [strip] faded
  /// in by [strength]. Only this wrapper is rebuilt per frame.
  Widget _edge({
    required String key,
    required Alignment alignment,
    required double strength,
    required Widget strip,
  }) {
    return Align(
      alignment: alignment,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: Opacity(key: ValueKey(key), opacity: strength, child: strip),
        ),
      ),
    );
  }

  double get _lagNow => _lag?.value ?? 0;

  /// The preview of one swipe: [content] in the space the card uncovers on
  /// the other side, faded in by [progress]. Only this wrapper is rebuilt per
  /// frame.
  Widget _side({
    required String key,
    required Alignment alignment,
    required double progress,
    required bool blocked,
    required Widget content,
  }) {
    return Align(
      alignment: alignment,
      child: FractionallySizedBox(
        widthFactor: SwipeTokens.sideWidthShare,
        child: IgnorePointer(
          child: ExcludeSemantics(
            child: Opacity(
              key: ValueKey(key),
              opacity: progress * (blocked ? SwipeTokens.blockedPreview : 1),
              child: content,
            ),
          ),
        ),
      ),
    );
  }

  /// What a preview shows: a ring with an icon, the label, an optional
  /// sub-label. Built once per rebuild of the deck and cached as its own
  /// layer, so the glow is not repainted, nor the text laid out, as the
  /// opacity moves; only the ring's lock scale listens to the drag.
  Widget _preview(
    BuildContext context, {
    required String key,
    required String label,
    required String? sub,
    required IconData icon,
    required bool blocked,
    required bool club,
  }) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final color = club ? _rightColor(colors) : colors.text2;
    final dir = club ? SwipeDirection.right : SwipeDirection.left;
    Widget ring({required bool locked}) => Container(
      width: SwipeTokens.ringSize,
      height: SwipeTokens.ringSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(
          alpha: club ? SwipeTokens.clubFillAlpha : SwipeTokens.keepFillAlpha,
        ),
        border: Border.all(
          color: color.withValues(
            alpha: club ? SwipeTokens.clubLineAlpha : SwipeTokens.keepLineAlpha,
          ),
          width: SwipeTokens.ringBorder,
        ),
        boxShadow: club && widget.rightTone != SwipeTone.plain
            ? [
                BoxShadow(
                  color: colors.accent.withValues(
                    alpha: locked
                        ? SwipeTokens.ringGlowLockedAlpha
                        : SwipeTokens.ringGlowAlpha,
                  ),
                  blurRadius: locked
                      ? SwipeTokens.ringGlowLockedBlur
                      : SwipeTokens.ringGlowBlur,
                ),
              ]
            : null,
      ),
      child: Icon(icon, color: color, size: SwipeTokens.iconSize),
    );
    final resting = ring(locked: false);
    final lockedRing = ring(locked: true);
    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, box) => FittedBox(
          // Large text wraps first, then the whole preview shrinks rather
          // than overflow a short deck.
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: box.maxWidth,
            child: Padding(
              padding: const EdgeInsets.all(Space.s8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedBuilder(
                    animation: _tick,
                    builder: (context, _) {
                      final locked = !blocked && _progress(dir) >= 1;
                      return Transform.scale(
                        key: ValueKey('${key}Ring'),
                        scale: locked ? SwipeTokens.lockScale : 1,
                        child: locked ? lockedRing : resting,
                      );
                    },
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
                      style: text.bodySmall?.copyWith(color: colors.text3),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The card of [item], built once per rebuild of the deck (never per frame
  /// of a drag or flight) and cached as its own layer: the transforms around
  /// it move that layer without repainting the card.
  Widget _card(BuildContext context, T item) =>
      RepaintBoundary(child: widget.cardBuilder(context, item));

  Map<CustomSemanticsAction, VoidCallback> _actions(T item) => {
    CustomSemanticsAction(label: widget.leftLabel): () =>
        _readerSwipe(item, SwipeDirection.left),
    CustomSemanticsAction(
      label: widget.rightLabelOf?.call(item) ?? widget.rightLabel,
    ): () =>
        _readerSwipe(item, SwipeDirection.right),
  };

  /// One card of the stack. The top and the behind card share one widget
  /// structure so a card keeps its state when it moves up to the top. Only
  /// the wrappers are rebuilt per frame; [card] is the same widget each time.
  Widget _layer(
    T item,
    Widget card, {
    required bool isTop,
    required Offset offset,
    required double scale,
    required double height,
    Map<CustomSemanticsAction, VoidCallback> actions = const {},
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
        customSemanticsActions: actions,
        child: ExcludeSemantics(
          excluding: !isTop,
          child: IgnorePointer(
            // The top card takes no touches while it flies: a second tap
            // would otherwise queue a second answer.
            ignoring: !isTop || _busy,
            child: Listener(
              onPointerDown: (_) => _cancelled = false,
              onPointerCancel: (_) => _cancelled = true,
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
                        // The card's own height, whatever the deck is laid out
                        // at (see [DeckHeight]); a no-op while they agree.
                        child: OverflowBox(
                          alignment: Alignment.topCenter,
                          minHeight: height,
                          maxHeight: height,
                          child: card,
                        ),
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
}

double _radians(double degrees) => degrees * math.pi / 180;
