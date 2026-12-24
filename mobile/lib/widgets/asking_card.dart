import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/theme/silk_tokens.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_type.dart';
import '../app/theme/number_tokens.dart';
import '../app/theme/pigments.dart';
import '../app/theme/tokens.dart';
import 'silk.dart';
import 'swipe_deck.dart';
import 'measure_height.dart';
import 'poster_text.dart';

/// The card that asks: black and brass, or a group's own [colour], with silk
/// flowing under the words. It fills a bounded height (an
/// [AskingStack] grows to fit it; elsewhere it scrolls when text needs more), else it is at least [AskingTokens.height].
///
/// `AskingCard(header: Text(payee), title: '₹640 for groceries?',
///   figure: AskFigure(amount: '₹640', line: 'Groceries?'), body: why,
///   actions: [AskingButton(label: yes, filled: true, onPressed: answer)])`
class AskingCard extends StatelessWidget {
  const AskingCard({
    super.key,
    required this.title,
    this.colour,
    this.header,
    this.headerGap = Space.screen,
    this.body,
    this.actions = const [],
    this.figure,
    this.minHeight = AskingTokens.height,
    this.oneRow = false,
    this.onTap,
  });

  /// A group's pigment: the card is then in that colour, not in brass.
  final Pigment? colour;

  /// Who or what is asked about, at the top.
  final Widget? header;

  /// Between [header] and what is under it: less when the header is itself a
  /// tall touch target.
  final double headerGap;

  /// The question in words.
  final String title;

  /// Stands in for [title] on the card, usually an [AskFigure]: a card about
  /// money leads with the amount. Screen readers still hear [title].
  final Widget? figure;

  /// The least height when the card has no bounded one.
  final double minHeight;
  final String? body;

  /// The answers, usually [AskingButton]s; they wrap when they do not fit.
  final List<Widget> actions;

  /// Lets the yes fill what the other answers leave of the row. When they do
  /// not fit, the yes takes a row of its own.
  final bool oneRow;

  /// A tap on the card away from its answers. Give the header a button that
  /// does the same: this one is not announced.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    // An [AskingStack] sizes itself by what the card's two ends need.
    final need = _NeedScope.of(context);
    Widget measured(int end, Widget child) => need == null
        ? child
        : MeasureHeight(onHeight: (h) => need.report(end, h), child: child);
    // The words follow the header; spare height goes above the answers.
    final top = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (header case final header?) ...[header, SizedBox(height: headerGap)],
        Semantics(
          header: true,
          label: figure == null ? null : title,
          excludeSemantics: figure != null,
          child:
              figure ??
              PosterText(
                title,
                style: FincyType.askTitle.copyWith(color: colors.askInk),
              ),
        ),
        if (body != null) ...[
          const SizedBox(height: Space.s4),
          Text(body!, style: FincyType.p.copyWith(color: colors.askSoft)),
        ],
      ],
    );
    final bottom = Padding(
      padding: const EdgeInsets.only(top: Space.screen),
      child: oneRow
          ? _AnswerRow(actions)
          : Wrap(spacing: Space.s8, runSpacing: Space.s8, children: actions),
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
                measured(0, top),
                if (actions.isNotEmpty) measured(1, bottom),
              ],
            ),
          ),
        ),
      ),
    );
    final colour = this.colour;
    final ground = colour == null ? colors.ask : Pigments.groupGround(colour);
    final face = ClipRRect(
      borderRadius: BorderRadius.circular(Radii.card),
      child: ColoredBox(
        color: ground,
        child: Silk(
          pigment: colour ?? Pigments.brass,
          flowing: true,
          ground: ground,
          strength: colour == null
              ? SilkTokens.flowStrength
              : SilkTokens.groupStrength,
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
    if (onTap == null) return face;
    return GestureDetector(
      excludeFromSemantics: true,
      onTap: onTap,
      child: face,
    );
  }
}

/// What a card about money leads with: a big [amount] (with its ₹ and paise
/// small) and the [line] that asks or says what it is.
class AskFigure extends StatelessWidget {
  const AskFigure({
    super.key,
    required this.amount,
    this.line,
    this.style = FincyType.askAmount,
  });

  /// As printed, such as "₹1,240.50".
  final String amount;
  final String? line;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final base = style.copyWith(color: colors.askInk);
    TextSpan small(String text, double share, [Color? color]) => TextSpan(
      text: text,
      style: base.apply(
        fontSizeFactor: share,
        letterSpacingFactor: 0,
        color: color,
      ),
    );
    final sign = amount.indexOf('₹');
    final dot = amount.lastIndexOf('.');
    final end = dot < 0 ? amount.length : dot;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text.rich(
            TextSpan(
              style: base,
              children: [
                if (sign >= 0) ...[
                  TextSpan(text: amount.substring(0, sign)),
                  small('₹', AskingTokens.rupeeShare),
                ],
                TextSpan(text: amount.substring(sign + 1, end)),
                if (dot >= 0)
                  small(
                    amount.substring(dot),
                    AskingTokens.paiseShare,
                    colors.askSoft,
                  ),
              ],
            ),
          ),
        ),
        if (line case final line?) ...[
          const SizedBox(height: Space.s12),
          Text(line, style: FincyType.askLine.copyWith(color: colors.askInk)),
        ],
      ],
    );
  }
}

/// The answers of a one-row card, every label at full size.
class _AnswerRow extends StatelessWidget {
  const _AnswerRow(this.actions);

  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final buttons = actions.whereType<AskingButton>();
      final need = buttons.fold<double>(
        Space.s8 * (actions.length - 1),
        (sum, button) => sum + button._width(context),
      );
      Widget row(List<Widget> children) => Row(
        spacing: Space.s8,
        children: [
          for (final (i, child) in children.indexed)
            if (i == 0) Expanded(child: child) else child,
        ],
      );
      if (need <= box.maxWidth) return row(actions);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s8,
        children: [
          actions.first,
          if (actions.length > 1)
            Row(
              spacing: Space.s8,
              children: [
                for (final action in actions.skip(1)) Expanded(child: action),
              ],
            ),
        ],
      );
    },
  );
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

  static final TextStyle _style = FincyType.p.copyWith(
    fontWeight: FontWeight.w500,
  );
  static const EdgeInsets _padding = EdgeInsets.symmetric(
    horizontal: Space.s12,
  );

  /// The least width that shows the whole label.
  double _width(BuildContext context) {
    final words = TextPainter(
      text: TextSpan(text: label, style: _style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: AskingTokens.buttonLines,
    )..layout();
    final width = words.width.ceilToDouble() + _padding.horizontal + 2;
    words.dispose();
    return math.max(width, Space.minTarget);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    const size = Size(Space.minTarget, AskingTokens.buttonHeight);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Radii.control),
    );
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
              padding: _padding,
              textStyle: _style,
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
              padding: _padding,
              textStyle: _style,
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
