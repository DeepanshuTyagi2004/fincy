import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/dealt.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_type.dart';
import '../app/theme/number_tokens.dart';
import '../app/theme/tokens.dart';
import 'silk.dart';
import 'swipe_deck.dart';
import 'measure_height.dart';
import 'poster_text.dart';

/// The card that asks: the opposite of the page, over its dealt colour and
/// silk, quiet enough for the words. It fills a bounded height (an
/// [AskingStack] grows to fit it; elsewhere it scrolls when text needs more), else it is at least [AskingTokens.height].
///
/// `AskingCard(dealt: ref.dealt('payment:$id'),
///   header: Text(payee), title: '₹640 for groceries?', body: why,
///   actions: [AskingButton(label: yes, filled: true, onPressed: answer)])`
class AskingCard extends StatelessWidget {
  const AskingCard({
    super.key,
    required this.dealt,
    required this.title,
    this.heights,
    this.header,
    this.body,
    this.actions = const [],
    this.figure,
    this.minHeight = AskingTokens.height,
    this.oneRow = false,
  });

  final Dealt dealt;

  /// From `spendingHeights`: the shape the silk follows.
  final List<double>? heights;

  /// Who or what is asked about, at the top.
  final Widget? header;

  /// The question, set large.
  final String title;

  /// Stands in for [title] (a big amount); [title] is then not drawn.
  final Widget? figure;

  /// The least height when the card has no bounded one.
  final double minHeight;
  final String? body;

  /// The answers, usually [AskingButton]s; they wrap when they do not fit.
  final List<Widget> actions;

  /// Keeps the answers on one row, each label shrinking to its share.
  final bool oneRow;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    // An [AskingStack] sizes itself by what the card's two ends need.
    final need = _NeedScope.of(context);
    Widget measured(int end, Widget child) => need == null
        ? child
        : MeasureHeight(onHeight: (h) => need.report(end, h), child: child);
    final bottom = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: Space.s32),
        figure ??
            Semantics(
              header: true,
              child: PosterText(
                title,
                style: FincyType.say34.copyWith(color: colors.askInk),
              ),
            ),
        if (body != null) ...[
          const SizedBox(height: Space.s8),
          Text(body!, style: FincyType.p.copyWith(color: colors.askSoft)),
        ],
        if (actions.isNotEmpty) ...[
          const SizedBox(height: Space.s16),
          if (oneRow)
            Row(
              spacing: Space.s8,
              children: [
                for (final action in actions)
                  Expanded(
                    // Longer words get more of the row.
                    flex: action is AskingButton
                        ? action.label.length + AskingTokens.flexPad
                        : AskingTokens.flexPad,
                    child: action,
                  ),
              ],
            )
          else
            Wrap(spacing: Space.s8, runSpacing: Space.s8, children: actions),
        ],
      ],
    );
    final card = LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: double.infinity,
            minHeight: box.hasBoundedHeight ? box.maxHeight : minHeight,
          ),
          child: Padding(
            padding: const EdgeInsets.all(Space.screen),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                measured(0, header ?? const SizedBox.shrink()),
                measured(1, bottom),
              ],
            ),
          ),
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.card),
      child: ColoredBox(
        color: colors.ask,
        child: Silk(
          pigment: dealt.pigment,
          flow: dealt.flow,
          heights: heights,
          child: DefaultTextStyle.merge(
            style: FincyType.body.copyWith(color: colors.askInk),
            child: IconTheme.merge(
              data: IconThemeData(color: colors.askInk),
              child: card,
            ),
          ),
        ),
      ),
    );
  }
}

/// A button on an [AskingCard]: [filled] is the yes, else a quiet outline.
///
/// `AskingButton(label: l10n.yes, filled: true, onPressed: answer)`
class AskingButton extends StatelessWidget {
  const AskingButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.filled = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    const size = Size(Space.minTarget, AskingTokens.buttonHeight);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Radii.control),
    );
    const padding = EdgeInsets.symmetric(horizontal: Space.s16);
    final words = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(label, maxLines: AskingTokens.buttonLines, softWrap: false),
    );
    return filled
        ? FilledButton(
            onPressed: onPressed,
            style: FilledButton.styleFrom(
              backgroundColor: colors.askInk,
              foregroundColor: colors.ask,
              minimumSize: size,
              padding: padding,
              shape: shape,
            ),
            child: words,
          )
        : OutlinedButton(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.askInk,
              side: BorderSide(color: colors.askLine),
              minimumSize: size,
              padding: padding,
              shape: shape,
            ),
            child: words,
          );
  }
}

/// Carries a card's measured ends up to its [AskingStack].
class _NeedScope extends InheritedWidget {
  const _NeedScope({required this.report, required super.child});

  final void Function(int end, double height) report;

  static _NeedScope? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_NeedScope>();

  @override
  bool updateShouldNotify(_NeedScope old) => false;
}

/// The stack of asking cards: swipe right for yes, left for later, on top of
/// [SwipeDeck], so blocked swipes, a failed save coming back, undo (put the
/// item back in [items]) and the screen-reader actions all work as there.
/// Buttons on a card do the same through the controller handed to
/// [cardBuilder].
///
/// ```dart
/// AskingStack<Question>(items: open, itemKey: (q) => q.key,
///   yesLabel: yes, laterLabel: later, onSwiped: answer,
///   cardBuilder: (context, q, deck) => AskingCard(..., actions: [
///     AskingButton(label: yes, filled: true,
///       onPressed: () => deck.swipe(SwipeDirection.right))]))
/// ```
class AskingStack<T> extends StatefulWidget {
  const AskingStack({
    super.key,
    required this.items,
    required this.itemKey,
    required this.cardBuilder,
    required this.onSwiped,
    required this.yesLabel,
    required this.laterLabel,
    this.yesLabelOf,
    this.canSwipe,
    this.blockedHint,
    this.onBlockedAction,
    this.onEmpty,
    this.controller,
    this.onShownChanged,
    this.height = AskingTokens.height,
  });

  final List<T> items;
  final Object Function(T item) itemKey;
  final Widget Function(BuildContext context, T item, SwipeDeckController deck)
  cardBuilder;

  /// Right is yes, left is later.
  final Future<void> Function(T item, SwipeDirection dir) onSwiped;
  final String yesLabel;
  final String laterLabel;
  final String Function(T item)? yesLabelOf;
  final bool Function(T item, SwipeDirection dir)? canSwipe;
  final String? Function(T item, SwipeDirection dir)? blockedHint;
  final void Function(T item, SwipeDirection dir)? onBlockedAction;
  final Widget Function(BuildContext context)? onEmpty;
  final SwipeDeckController? controller;
  final VoidCallback? onShownChanged;

  /// Card height at normal text size. Null fills the parent (a full page, or
  /// a `DeckHeight`).
  final double? height;

  @override
  State<AskingStack<T>> createState() => _AskingStackState<T>();
}

class _AskingStackState<T> extends State<AskingStack<T>> {
  SwipeDeckController? _own;
  bool _hinting = false;

  /// What each card's header and foot measured, by item key.
  final _needs = <Object, List<double>>{};

  void _report(Object key, int end, double height) {
    final ends = _needs[key] ??= [0, 0];
    if (!mounted || ends[end] == height) return;
    setState(() => ends[end] = height);
  }

  double _need() {
    var most = 0.0;
    for (final item in widget.items) {
      if (_needs[widget.itemKey(item)] case [final top, final foot]) {
        most = math.max(most, top + foot + Space.screen * 2);
      }
    }
    return most;
  }

  SwipeDeckController get _deck =>
      widget.controller ?? (_own ??= SwipeDeckController());

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) {
      return widget.onEmpty?.call(context) ?? const SizedBox.shrink();
    }
    final deck = SwipeDeck<T>(
      items: widget.items,
      itemKey: widget.itemKey,
      cardBuilder: (context, item) {
        final key = widget.itemKey(item);
        return _NeedScope(
          report: (end, height) => _report(key, end, height),
          child: Builder(
            builder: (context) => widget.cardBuilder(context, item, _deck),
          ),
        );
      },
      onSwiped: widget.onSwiped,
      leftLabel: widget.laterLabel,
      rightLabel: widget.yesLabel,
      rightLabelOf: widget.yesLabelOf,
      leftIcon: Icons.schedule_rounded,
      rightIcon: Icons.check_rounded,
      rightTone: SwipeTone.plain,
      canSwipe: widget.canSwipe,
      blockedHint: widget.blockedHint,
      onBlockedAction: widget.onBlockedAction,
      onEmpty: widget.onEmpty,
      controller: _deck,
      onShownChanged: widget.onShownChanged,
      // A sized stack makes room for the hint only while one shows.
      onHintChanged: widget.height == null
          ? null
          : (on) {
              if (mounted) setState(() => _hinting = on);
            },
    );
    final height = widget.height;
    if (height == null) return deck;
    final growth = MediaQuery.textScalerOf(
      context,
    ).scale(1).clamp(1.0, AskingTokens.maxGrowth);
    return SizedBox(
      height:
          math.max(height * growth, _need()) + (_hinting ? Space.minTarget : 0),
      child: deck,
    );
  }
}
