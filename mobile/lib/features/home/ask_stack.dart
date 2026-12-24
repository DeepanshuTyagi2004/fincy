import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/dealt.dart';
import '../../app/format.dart';
import '../calendar/calendar_providers.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/asking_card.dart';
import '../../widgets/control_tap.dart';
import '../../widgets/swipe_deck.dart';
import '../balance/balance_gaps.dart';
import '../linked/linked_providers.dart';
import '../shell/fincy_snack.dart';
import '../sorting/answer_question.dart';
import '../sorting/asks.dart';
import '../sorting/sorting_providers.dart';
import '../transaction/entry_display.dart';
import '../../widgets/silk.dart';
import '../../app/theme/number_tokens.dart';
import '../../app/categories.dart';

/// Home's one stack of asking cards ([watchAsks]). Right is yes, left is
/// later: a payment question goes to the back in the engine (and stays there),
/// a linked or balance card goes to the back for this visit. A card's colour
/// stays with its payment.
class HomeAskStack extends ConsumerStatefulWidget {
  const HomeAskStack({super.key, this.padding = EdgeInsets.zero});

  /// Space around the stack, only while it shows.
  final EdgeInsetsGeometry padding;

  @override
  ConsumerState<HomeAskStack> createState() => _HomeAskStackState();
}

class _HomeAskStackState extends ConsumerState<HomeAskStack> {
  final _controller = SwipeDeckController();

  /// Cards swiped to the back, in the order swiped.
  final _later = <String>[];

  /// Bumped to give a card back: the deck marks a swiped key done.
  final _round = <String, int>{};

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Object _keyOf(Ask a) => '${a.key}#${_round[a.key] ?? 0}';

  /// After the frame: the deck marks the card done once its swipe returns.
  void _comeBack(String key) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _round[key] = (_round[key] ?? 0) + 1);
    });
  }

  OverlayState get _overlay => Overlay.of(context, rootOverlay: true);

  CategoryQuestion? _live(String key) => ref
      .read(categoryQuestionsProvider)
      .value
      ?.where((q) => q.key == key)
      .firstOrNull;

  Future<void> _answer(
    PaymentAsk ask,
    String category, {
    required bool always,
  }) async {
    final applied = await answerQuestion(
      ref,
      _overlay,
      ask.question,
      category,
      always: always,
      onUndo: () => _comeBack(ask.key),
    );
    // Gone or changed meanwhile: ask again as it is now.
    if (!applied) _comeBack(ask.key);
  }

  Future<void> _change(PaymentAsk ask) async {
    final choice = await pickCategory(context, ask.question);
    if (choice == null || !mounted) return;
    await _answer(ask, choice.category, always: choice.always);
  }

  Future<bool> _link(LinkSuggestion s, {required bool club}) async {
    final overlay = _overlay;
    final l10n = AppLocalizations.of(context);
    final ok = await answerLink(
      context,
      ref,
      (engine) => club
          ? engine.clubGroup(
              s.id,
              memberTxnIds: {for (final m in s.members) m.id},
            )
          : engine.keepSeparate(s.id),
    );
    if (ok) {
      showFincyIsland(
        overlay,
        club ? l10n.linkedCountedAsOne : l10n.linkedKeptApart,
      );
    }
    return ok;
  }

  Future<void> _onSwiped(Ask ask, SwipeDirection dir) async {
    final right = dir == SwipeDirection.right;
    switch (ask) {
      case PaymentAsk(:final question):
        final live = _live(question.key);
        // Never answer a question that is gone.
        if (live == null) return;
        if (!right) {
          await snoozeQuestion(ref, live);
          // Also behind the linked and balance cards, for this visit.
          if (mounted) _toBack(ask.key);
          return;
        }
        final guess = question.guess;
        // A guess that changed while the card flew is not what was said yes to.
        if (guess == null || live.guess != guess) return _comeBack(ask.key);
        await _answer(ask, guess, always: question.rulePattern != null);
      case LinkAsk(:final suggestion):
        if (!right) return _toBack(ask.key);
        if (!await _link(suggestion, club: true)) _comeBack(ask.key);
      case GapAsk(:final gap):
        if (!right) return _toBack(ask.key);
        addBalanceGap(context, gap);
        // Saving the payment closes the gap; backing out leaves the card.
        _comeBack(ask.key);
    }
  }

  void _toBack(String key) {
    _later
      ..remove(key)
      ..add(key);
    _comeBack(key);
  }

  bool _canSwipe(Ask a, SwipeDirection dir) =>
      dir == SwipeDirection.left ||
      a is! PaymentAsk ||
      a.question.guess != null;

  /// The shape the cards' silk follows: this month's daily spend in the
  /// card's category when it has [_silkPayments] of them, else all spending.
  List<double>? Function(String? category) _silkHeights() {
    final ist = istNow(ref.watch(nowProvider));
    final month = (year: ist.year, month: ist.month);
    final all = ref.watch(monthSpendProvider(month)).value;
    if (all == null || all.isEmpty) return (_) => null;
    final days = <String, List<int>>{};
    final counts = <String, int>{};
    for (final e in ref.watch(ledgerProvider).value ?? const <LedgerEntry>[]) {
      if (e.ledgerClass != LedgerClass.spend || e.excluded) continue;
      final at = istNow(e.occurredAt);
      if (at.year != ist.year || at.month != ist.month || at.day > ist.day) {
        continue;
      }
      (days[e.category] ??= List.filled(ist.day, 0))[at.day - 1] +=
          e.amount.value;
      counts[e.category] = (counts[e.category] ?? 0) + 1;
    }
    final total = spendingHeights([
      for (var d = 1; d <= ist.day; d++) all[d]?.value ?? 0,
    ]);
    final shapes = <String, List<double>>{
      for (final MapEntry(:key, :value) in days.entries)
        if (counts[key]! >= _silkPayments) key: spendingHeights(value),
    };
    return (category) => shapes[category] ?? total;
  }

  static const int _silkPayments = 8;

  @override
  Widget build(BuildContext context) {
    final asks = watchAsks(ref);
    if (asks.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final byKey = {for (final a in asks) a.key: a};
    final silk = _silkHeights();
    final items = [
      for (final a in asks)
        if (!_later.contains(a.key)) a,
      for (final key in _later) ?byKey[key],
    ];
    return Padding(
      padding: widget.padding,
      child: AskingStack<Ask>(
        controller: _controller,
        items: items,
        itemKey: _keyOf,
        yesLabel: l10n.justPaidYes,
        laterLabel: l10n.justPaidLater,
        yesLabelOf: (a) => switch (a) {
          PaymentAsk(:final question) when question.guess != null => askYes(
            l10n,
            question.guess!,
          ),
          PaymentAsk() => l10n.justPaidPick,
          LinkAsk() => l10n.askCountAsOne,
          GapAsk() => l10n.balanceGapAdd,
        },
        canSwipe: _canSwipe,
        blockedHint: (a, dir) =>
            _canSwipe(a, dir) ? null : l10n.justPaidPickFirst,
        // A screen reader's Yes with nothing to say yes to opens the choices.
        onBlockedAction: (a, dir) {
          if (a is PaymentAsk && dir == SwipeDirection.right) {
            unawaited(_change(a));
          }
        },
        onSwiped: _onSwiped,
        cardBuilder: (context, a, deck) =>
            _card(context, a, asks.length, deck, silk),
      ),
    );
  }

  Widget _card(
    BuildContext context,
    Ask ask,
    int left,
    SwipeDeckController deck,
    List<double>? Function(String? category) silk,
  ) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(nowProvider);
    final (who, title, body, actions, open) = switch (ask) {
      PaymentAsk(:final question) => (
        question.shown.payeeLabelText(l10n),
        askTitle(context, question),
        askDetail(l10n, question, now),
        [
          if (question.guess case final guess?) ...[
            AskingButton(
              key: const ValueKey('ask-yes'),
              label: askYes(l10n, guess),
              filled: true,
              onPressed: () => deck.swipe(SwipeDirection.right),
            ),
            AskingButton(
              key: const ValueKey('ask-change'),
              label: l10n.justPaidChange,
              onPressed: () => _change(ask),
            ),
          ] else
            AskingButton(
              key: const ValueKey('ask-pick'),
              label: l10n.justPaidPick,
              filled: true,
              onPressed: () => _change(ask),
            ),
          AskingButton(
            key: const ValueKey('ask-split'),
            label: l10n.justPaidSplit,
            onPressed: () => splitFromQuestion(context, question),
          ),
        ],
        () => context.push(Routes.txn(question.shown.id)),
      ),
      LinkAsk(:final suggestion) => (
        suggestion.counterparty,
        l10n.askLinkTitle(suggestion.members.length, suggestion.counterparty),
        askLinkBody(context, suggestion),
        [
          AskingButton(
            key: const ValueKey('ask-club'),
            label: l10n.askCountAsOne,
            filled: true,
            onPressed: () => deck.swipe(SwipeDirection.right),
          ),
          AskingButton(
            key: const ValueKey('ask-keep'),
            label: l10n.askKeepApart,
            onPressed: () => _link(suggestion, club: false),
          ),
          AskingButton(
            key: const ValueKey('ask-see'),
            label: l10n.askSeeLinked,
            onPressed: () => context.push(Routes.linkedGroupOf(suggestion.id)),
          ),
        ],
        () => context.push(Routes.linkedGroupOf(suggestion.id)),
      ),
      GapAsk(:final gap) => (
        l10n.askGapAccount(gap.bank, gap.accountLast4),
        gap.direction == Direction.credit
            ? l10n.askGapReceived(askMoney(context, gap.amount))
            : l10n.askGapSpent(askMoney(context, gap.amount)),
        balanceGapWindow(context, gap, now),
        [
          AskingButton(
            key: const ValueKey('ask-add'),
            label: l10n.balanceGapAdd,
            filled: true,
            onPressed: () => addBalanceGap(context, gap),
          ),
          AskingButton(
            key: const ValueKey('ask-not-now'),
            label: l10n.balanceGapNotNow,
            onPressed: () => unawaited(dismissBalanceGap(ref, gap)),
          ),
        ],
        () => context.push(Routes.balanceChecks),
      ),
    };
    final heights = silk(switch (ask) {
      PaymentAsk(:final question) => question.guess?.split('/').first,
      _ => null,
    });
    final figure = switch (ask) {
      PaymentAsk(:final question) => AskFigure(
        amount: askMoney(context, question.shown.amount),
        line: question.guess == null
            ? l10n.askNoGuess
            : l10n.askQuestion(categoryLabel(l10n, question.guess!)),
      ),
      GapAsk(:final gap) => AskFigure(
        amount: askMoney(context, gap.amount),
        line: gap.direction == Direction.credit
            ? l10n.askGapReceivedLine
            : l10n.askGapSpentLine,
      ),
      LinkAsk() => null,
    };
    return AskingCard(
      key: ValueKey('ask-card-${ask.key}'),
      dealt: ref.dealt(ask.dealKey),
      header: _CardHeader(who: who, left: left, onOpen: open),
      title: title,
      figure: figure,
      body: body,
      actions: actions,
      oneRow: true,
      heights: heights,
      onTap: open,
    );
  }
}

/// Who is asked about, and how many wait ("4 to answer", which opens them).
class _CardHeader extends StatelessWidget {
  const _CardHeader({
    required this.who,
    required this.left,
    required this.onOpen,
  });

  final String who;
  final int left;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final count = l10n.askToAnswer(left);
    return Row(
      children: [
        Expanded(
          child: Semantics(
            button: true,
            onTap: onOpen,
            child: GestureDetector(
              key: const ValueKey('ask-open'),
              behavior: HitTestBehavior.opaque,
              onTap: onOpen,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: Space.minTarget),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  heightFactor: 1,
                  child: Text(
                    who,
                    maxLines: AskingTokens.buttonLines,
                    overflow: TextOverflow.ellipsis,
                    style: FincyType.body.copyWith(
                      color: colors.askInk,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: Space.s12),
        // Large text: the count shrinks before it pushes past the card.
        Flexible(
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            heightFactor: 1,
            child: Semantics(
              button: true,
              label: count,
              excludeSemantics: true,
              onTap: () => context.push(Routes.justPaid),
              child: ControlTap(
                key: const ValueKey('ask-count'),
                radius: Radii.pill,
                onTap: () => context.push(Routes.justPaid),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: Space.minTarget),
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        shape: StadiumBorder(
                          side: BorderSide(color: colors.askLine),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Space.s12,
                          vertical: Space.s4,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            count,
                            maxLines: AskingTokens.buttonLines,
                            softWrap: false,
                            style: FincyType.s.copyWith(color: colors.askInk),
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
      ],
    );
  }
}
