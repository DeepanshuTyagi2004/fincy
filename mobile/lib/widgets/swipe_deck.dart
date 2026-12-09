import 'package:flutter/material.dart';

enum SwipeDirection { left, right }

/// TEMPORARY stub of the real swipe deck (replaced on merge): renders the top
/// item and answers through the controller.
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
  final Object Function(T) itemKey;
  final Widget Function(BuildContext, T) cardBuilder;
  final Future<void> Function(T, SwipeDirection) onSwiped;
  final String leftLabel;
  final String rightLabel;
  final bool Function(T, SwipeDirection)? canSwipe;
  final String Function(T, SwipeDirection)? blockedHint;
  final Widget Function(BuildContext)? onEmpty;
  final SwipeDeckController? controller;

  @override
  State<SwipeDeck<T>> createState() => _SwipeDeckState<T>();
}

class _SwipeDeckState<T> extends State<SwipeDeck<T>> {
  final _done = <Object>{};

  List<T> get _left => [
    for (final i in widget.items)
      if (!_done.contains(widget.itemKey(i))) i,
  ];

  Future<void> _swipe(SwipeDirection d) async {
    final left = _left;
    if (left.isEmpty) return;
    final item = left.first;
    if (!(widget.canSwipe?.call(item, d) ?? true)) return;
    await widget.onSwiped(item, d);
    if (mounted) setState(() => _done.add(widget.itemKey(item)));
    widget.controller?._changed();
  }

  @override
  void initState() {
    super.initState();
    widget.controller?._bind(_swipe, () => _left.length);
  }

  @override
  Widget build(BuildContext context) {
    final left = _left;
    if (left.isEmpty) return widget.onEmpty?.call(context) ?? const SizedBox();
    return widget.cardBuilder(context, left.first);
  }
}

class SwipeDeckController extends ChangeNotifier {
  Future<void> Function(SwipeDirection)? _swipe;
  int Function()? _remaining;

  void _bind(Future<void> Function(SwipeDirection) s, int Function() r) {
    _swipe = s;
    _remaining = r;
  }

  Future<void> swipe(SwipeDirection dir) async => _swipe?.call(dir);

  int get remaining => _remaining?.call() ?? 0;

  void _changed() => notifyListeners();
}
