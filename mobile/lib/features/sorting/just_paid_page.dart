import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/async_keep.dart';
import '../../app/categories.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/read_glow_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/states.dart';
import '../../widgets/swipe_deck.dart';
import '../shell/fincy_snack.dart';
import '../transaction/entry_display.dart';
import 'answer_question.dart';
import 'full_question_card.dart';
import 'sorting_providers.dart';

/// The Just paid questions one at a time, full size (`/just-paid`).
///
/// The deck is the list as it was when the page opened, so an answer never
/// reshuffles it; a question that arrives meanwhile waits for the next visit.
/// "Later" moves the card to the end of that list.
class JustPaidPage extends ConsumerStatefulWidget {
  const JustPaidPage({super.key, this.questionKey});

  /// Opens the page with this question (`?q=`) first; the rest follow in
  /// their usual order. A key that is not in the list changes nothing.
  final String? questionKey;

  @override
  ConsumerState<JustPaidPage> createState() => _JustPaidPageState();
}

/// A question in the deck. [round] grows each time Later sends it to the back,
/// so the deck sees it as a new card.
class _Slot {
  const _Slot(this.question, this.round);

  final CategoryQuestion question;
  final int round;

  String get key => '${question.key}#$round';
}

typedef _Choice = ({String category, bool always});

/// A pick on the back, with the question the user saw when they made it.
typedef _Pick = ({CategoryQuestion q, String category, bool always});

class _JustPaidPageState extends ConsumerState<JustPaidPage> {
  final _controller = SwipeDeckController();
  final _flipped = <String>{};
  final _scope = <String, bool>{};
  final _chosen = <String, _Pick>{};
  final _answered = <String>{};
  // Keys whose answer is being written: the list may drop them meanwhile.
  final _answering = <String>{};
  List<_Slot> _deck = const [];
  int _total = 0;
  // Payments sorted so far: a whole payee for "Always", else one.
  int _sorted = 0;
  bool _seeded = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _seed(List<CategoryQuestion> current) {
    if (_seeded) return;
    _seeded = true;
    final only = widget.questionKey;
    final first = current.where((q) => q.key == only);
    final shown = [...first, ...current.where((q) => q.key != only)];
    _deck = [for (final q in shown) _Slot(q, 0)];
    _total = shown.length;
  }

  /// Drops cards whose payee got sorted meanwhile (a rule can sort another
  /// payee's payments too): they are not questions any more. Answered cards
  /// stay, for the counts.
  void _reconcile(List<CategoryQuestion> current) {
    final live = {for (final q in current) q.key: q};
    final keys = live.keys.toSet();
    final gone = {
      for (final s in _deck)
        if (!keys.contains(s.question.key) &&
            !_answered.contains(s.question.key) &&
            !_answering.contains(s.question.key))
          s.question.key,
    };
    // Survivors keep their place but show the live question: a rule may have
    // sorted the payment a card showed, and another is its newest now. A card
    // being answered keeps the question the user saw.
    _deck = [
      for (final s in _deck)
        if (!gone.contains(s.question.key))
          _answered.contains(s.question.key) ||
                  _answering.contains(s.question.key)
              ? s
              : _Slot(live[s.question.key]!, s.round),
    ];
    _total -= gone.length;
    for (final k in gone) {
      _flipped.remove(k);
      _scope.remove(k);
      _chosen.remove(k);
    }
  }

  bool _always(CategoryQuestion q) => _scope[q.key] ?? q.rulePattern != null;

  _Choice? _choiceOf(CategoryQuestion q) {
    final chosen = _chosen[q.key];
    if (chosen != null) {
      return (category: chosen.category, always: chosen.always);
    }
    final guess = q.guess;
    return guess == null ? null : (category: guess, always: _always(q));
  }

  /// Not while the card is turned over, and no yes without a guess, unless a
  /// pick on the back already chose the category.
  bool _canSwipe(_Slot slot, SwipeDirection dir) {
    final q = slot.question;
    if (dir == SwipeDirection.right && _chosen.isNotEmpty) {
      return _chosen.containsKey(q.key);
    }
    return !_flipped.contains(q.key) &&
        (dir == SwipeDirection.left || q.guess != null);
  }

  /// Another card's pick is waiting for its card to fly off.
  bool _waitsForOther(_Slot slot) =>
      _chosen.isNotEmpty && !_chosen.containsKey(slot.question.key);

  /// "Pick a category first", for a yes with nothing to say yes to. None for
  /// a Later, a card with a guess (it is only turned over), or while another
  /// card's pick waits (picking is not the fix).
  String? _blockedHint(_Slot slot, SwipeDirection dir, AppLocalizations l10n) =>
      dir == SwipeDirection.right &&
          slot.question.guess == null &&
          !_waitsForOther(slot)
      ? l10n.justPaidPickFirst
      : null;

  /// A screen-reader Later or Yes the deck refused. The front turns over to
  /// the choices (it has no guess). The back acts like the front: Later sends
  /// the card back, Yes takes the guess, and with no guess the deck says to
  /// pick first.
  void _readerBlocked(_Slot slot, SwipeDirection dir) {
    final key = slot.question.key;
    // A pick is on its way (this card's or another's): the deck is busy.
    if (_chosen.isNotEmpty) return;
    if (!_flipped.contains(key)) {
      setState(() => _flipped.add(key));
      return;
    }
    if (dir == SwipeDirection.left || slot.question.guess != null) {
      setState(() => _flipped.remove(key));
    }
    unawaited(_controller.swipe(dir));
  }

  /// A pick on the card: remember it with the question the user saw and send
  /// the card off to the right. It answers its own card only: while a pick
  /// waits, no other card swipes right (see [_canSwipe]).
  Future<void> _answer(CategoryQuestion q, String category, bool always) async {
    // A pick is already flying: a second tap neither replaces it nor removes
    // it when its own flight ends.
    if (_chosen.isNotEmpty) return;
    setState(() => _chosen[q.key] = (q: q, category: category, always: always));
    await _controller.swipe(SwipeDirection.right);
    // Blocked (another card is on top): the pick is dropped, so it does not
    // block the card that is.
    if (mounted && !_answering.contains(q.key) && !_answered.contains(q.key)) {
      setState(() => _chosen.remove(q.key));
    }
  }

  CategoryQuestion? _live(String key) => ref
      .read(categoryQuestionsProvider)
      .value
      ?.where((c) => c.key == key)
      .firstOrNull;

  /// The card flew off but nothing was answered: it comes back (same place)
  /// showing the live question, for the user to answer again.
  void _returnCard(_Slot slot) {
    final live = _live(slot.question.key);
    setState(() {
      _chosen.remove(slot.question.key);
      _flipped.remove(slot.question.key);
      _deck = [
        for (final s in _deck)
          if (s.key == slot.key) _Slot(live ?? s.question, s.round + 1) else s,
      ];
    });
  }

  Future<void> _onSwiped(_Slot slot, SwipeDirection dir) async {
    final q = slot.question;
    if (dir == SwipeDirection.left) {
      await snoozeQuestion(ref, q);
      if (!mounted) return;
      setState(() {
        _flipped.remove(q.key);
        _deck = [
          for (final s in _deck)
            if (s.key != slot.key) s,
          _Slot(q, slot.round + 1),
        ];
      });
      return;
    }
    final picked = _chosen[q.key];
    // What the user saw at the gesture, not the live question.
    final asked = picked?.q ?? q;
    final choice = _choiceOf(q)!;
    // A guess that changed while the card flew is not what the user said yes
    // to: the card comes back to be answered again.
    if (picked == null && _live(q.key)?.guess != q.guess) {
      _returnCard(slot);
      return;
    }
    _answering.add(q.key);
    bool applied;
    try {
      applied = await answerQuestion(
        ref,
        ScaffoldMessenger.of(context),
        asked,
        choice.category,
        always: choice.always,
      );
    } catch (_) {
      // The deck springs the card back; a pick on the back is forgotten, so
      // the next swipe uses the guess or the pills again.
      _chosen.remove(q.key);
      rethrow;
    } finally {
      _answering.remove(q.key);
    }
    if (!mounted) return;
    if (!applied) {
      _returnCard(slot);
      return;
    }
    setState(() {
      _chosen.remove(q.key);
      _answered.add(q.key);
      _sorted += choice.always && asked.rulePattern != null ? asked.count : 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final all = ref.watch(categoryQuestionsProvider);
    return FincyScaffold(
      body: all.whenKept(
        loading: () => LoadingState(message: l10n.homeLoading),
        error: (_, _) => ErrorState(
          title: l10n.homeErrorTitle,
          message: l10n.homeErrorMessage,
          actionLabel: l10n.homeErrorRetry,
          onAction: () => ref.invalidate(categoryQuestionsProvider),
          pinAction: true,
        ),
        data: (current) {
          _seed(current);
          _reconcile(current);
          return _body(context, l10n);
        },
      ),
    );
  }

  Widget _body(BuildContext context, AppLocalizations l10n) {
    final open = [
      for (final s in _deck)
        if (!_answered.contains(s.question.key)) s,
    ];
    final colors = context.fincyColors;
    final inset = FincyContentInset.of(context);
    // The deck and hint end above the home indicator and, while a snack shows
    // (Undo), above the snack: it never covers the Change / Yes pills.
    return ValueListenableBuilder<double>(
      valueListenable: fincySnackClearance,
      builder: (context, clearance, column) => AnimatedPadding(
        // Eased, so the deck does not jump when a snack comes or goes.
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : FincyDurations.m,
        curve: FincyCurves.standard,
        padding: EdgeInsets.only(bottom: inset + clearance),
        child: column,
      ),
      child: Column(
        children: [
          _TopBar(answered: _answered.length, total: _total),
          Expanded(
            key: const ValueKey('just-paid-deck'),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.screen,
                Space.s12,
                Space.screen,
                Space.s12,
              ),
              child: SwipeDeck<_Slot>(
                controller: _controller,
                items: _deck,
                itemKey: (s) => s.key,
                rightTone: SwipeTone.accent,
                leftLabel: l10n.justPaidLater,
                rightLabel: l10n.justPaidYes,
                leftSubLabel: (_) => l10n.justPaidBackOfStack,
                leftIcon: Icons.schedule_rounded,
                rightLabelOf: (s) {
                  final category = _choiceOf(s.question)?.category;
                  return category == null
                      ? l10n.justPaidPick
                      : categoryLabel(l10n, category);
                },
                rightIconOf: (s) {
                  final category = _choiceOf(s.question)?.category;
                  return category == null
                      ? Icons.help_outline_rounded
                      : categoryIcon(category);
                },
                rightSubLabel: (s) => _choiceOf(s.question)?.always ?? false
                    ? l10n.justPaidEveryPayee(
                        s.question.shown.payeeLabelText(l10n),
                      )
                    : l10n.txnCategoryJustThis,
                canSwipe: _canSwipe,
                blockedHint: (s, dir) => _blockedHint(s, dir, l10n),
                onBlockedAction: _readerBlocked,
                onSwiped: _onSwiped,
                // Only the top card is built in full: the card behind it is an
                // empty surface until it moves up.
                cardBuilder: (context, s) => s.key == open.first.key
                    ? _card(s.question)
                    : const FincyCard(child: SizedBox.expand()),
                onEmpty: (context) => EmptyState(
                  icon: Icons.check_circle_outline,
                  title: l10n.justPaidAllCaughtUp,
                  message: l10n.justPaidAllCaughtUpBody(_sorted),
                  actionLabel: l10n.justPaidBackHome,
                  onAction: () => context.canPop()
                      ? context.pop()
                      : context.go(Routes.home),
                ),
              ),
            ),
          ),
          if (open.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.s12),
              child: Text(
                l10n.justPaidSwipeHint,
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall!.copyWith(color: colors.text3),
              ),
            ),
        ],
      ),
    );
  }

  Widget _card(CategoryQuestion q) => FullQuestionCard(
    key: ValueKey('card-${q.key}'),
    question: q,
    flipped: _flipped.contains(q.key),
    onFlip: (flip) =>
        setState(() => flip ? _flipped.add(q.key) : _flipped.remove(q.key)),
    always: _always(q),
    onScope: (always) => setState(() => _scope[q.key] = always),
    onAnswer: (category, always) => _answer(q, category, always),
  );
}

/// The only chrome: a round close button, the progress line (answered of the
/// count when the page opened) and "{n} left".
class _TopBar extends StatelessWidget {
  const _TopBar({required this.answered, required this.total});

  final int answered;
  final int total;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final share = total == 0 ? 1.0 : answered / total;
    return Padding(
      padding: const EdgeInsets.only(
        top: Space.s8,
        left: Space.screen,
        right: Space.screen,
      ),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: l10n.justPaidCloseLabel,
            excludeSemantics: true,
            onTap: () => _close(context),
            child: FincyCard(
              key: const ValueKey('just-paid-close'),
              radius: Radii.pill,
              onTap: () => _close(context),
              child: const SizedBox.square(
                dimension: Space.minTarget,
                child: Icon(Icons.close_rounded),
              ),
            ),
          ),
          const SizedBox(width: Space.s16),
          Expanded(
            child: Semantics(
              label: l10n.justPaidProgressLabel(answered, total),
              child: ExcludeSemantics(
                child: Stack(
                  children: [
                    Container(
                      height: ReadGlowTokens.height,
                      color: colors.surface3,
                    ),
                    FractionallySizedBox(
                      key: const ValueKey('just-paid-progress'),
                      widthFactor: share,
                      child: Container(
                        height: ReadGlowTokens.height,
                        decoration: BoxDecoration(
                          color: colors.accent,
                          boxShadow: [
                            BoxShadow(
                              color: colors.accent.withValues(
                                alpha: ReadGlowTokens.glowAlpha,
                              ),
                              blurRadius: ReadGlowTokens.glowSigma,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: Space.s16),
          Text(
            l10n.justPaidLeft(total - answered),
            style: Theme.of(
              context,
            ).textTheme.labelMedium!.copyWith(color: colors.text2),
          ),
        ],
      ),
    );
  }

  void _close(BuildContext context) =>
      context.canPop() ? context.pop() : context.go(Routes.home);
}
