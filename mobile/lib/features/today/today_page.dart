import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/async_keep.dart';
import '../../app/categories.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/read_glow_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/states.dart';
import '../../widgets/swipe_deck.dart';
import '../sorting/answer_question.dart' show splitFromQuestion;
import '../sorting/full_question_card.dart';
import '../transaction/entry_display.dart';
import 'answer_today.dart';
import 'today_providers.dart';

/// Today's payments one at a time, full size (`/today`), starting at the
/// payment with [startId] (the one tapped on Home).
///
/// Like Just paid's page, the deck is the list as it was when the page opened,
/// so an answer never reshuffles it; a payment that arrives meanwhile waits
/// for the next visit. "Later" moves the card to the end.
class TodayPage extends ConsumerStatefulWidget {
  const TodayPage({super.key, this.startId});

  final int? startId;

  @override
  ConsumerState<TodayPage> createState() => _TodayPageState();
}

/// A payment in the deck. [round] grows each time Later sends it to the back,
/// so the deck sees it as a new card.
class _Slot {
  const _Slot(this.payment, this.round);

  final TodayPayment payment;
  final int round;

  String get key => '${payment.question.key}#$round';
}

typedef _Pick = ({TodayPayment p, String category, bool always});

class _TodayPageState extends ConsumerState<TodayPage> {
  final _controller = SwipeDeckController();
  final _flipped = <String>{};
  final _scope = <String, bool>{};
  final _chosen = <String, _Pick>{};
  final _answered = <String>{};
  // Keys whose answer is being written: the list may drop them meanwhile.
  final _answering = <String>{};
  List<_Slot> _deck = const [];
  int _total = 0;
  bool _seeded = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _seed(List<TodayPayment> current) {
    if (_seeded) return;
    _seeded = true;
    final at = current.indexWhere((p) => p.entry.id == widget.startId);
    final ordered = at <= 0
        ? current
        : [...current.sublist(at), ...current.sublist(0, at)];
    _deck = [for (final p in ordered) _Slot(p, 0)];
    _total = current.length;
  }

  /// Drops cards handled elsewhere meanwhile; survivors show the live payment
  /// (a rule may have sorted it). Answered cards stay, for the counts.
  void _reconcile(List<TodayPayment> current) {
    final live = {for (final p in current) p.question.key: p};
    bool keeps(_Slot s) =>
        _answered.contains(s.payment.question.key) ||
        _answering.contains(s.payment.question.key);
    final gone = {
      for (final s in _deck)
        if (!live.containsKey(s.payment.question.key) && !keeps(s))
          s.payment.question.key,
    };
    _deck = [
      for (final s in _deck)
        if (!gone.contains(s.payment.question.key))
          keeps(s) ? s : _Slot(live[s.payment.question.key]!, s.round),
    ];
    _total -= gone.length;
    for (final k in gone) {
      _flipped.remove(k);
      _scope.remove(k);
      _chosen.remove(k);
    }
  }

  bool _always(TodayPayment p) =>
      _scope[p.question.key] ?? p.question.rulePattern != null;

  _Pick? _choiceOf(TodayPayment p) {
    final chosen = _chosen[p.question.key];
    if (chosen != null) return chosen;
    final answer = todayAnswerOf(p);
    return answer == null ? null : (p: p, category: answer, always: _always(p));
  }

  bool _canSwipe(_Slot slot, SwipeDirection dir) {
    final p = slot.payment;
    if (dir == SwipeDirection.right && _chosen.isNotEmpty) {
      return _chosen.containsKey(p.question.key);
    }
    return !_flipped.contains(p.question.key) &&
        (dir == SwipeDirection.left || todayAnswerOf(p) != null);
  }

  bool _waitsForOther(_Slot slot) =>
      _chosen.isNotEmpty && !_chosen.containsKey(slot.payment.question.key);

  String? _blockedHint(_Slot slot, SwipeDirection dir, AppLocalizations l10n) =>
      dir == SwipeDirection.right &&
          todayAnswerOf(slot.payment) == null &&
          !_waitsForOther(slot)
      ? l10n.justPaidPickFirst
      : null;

  void _readerBlocked(_Slot slot, SwipeDirection dir) {
    final key = slot.payment.question.key;
    if (_chosen.isNotEmpty) return;
    if (!_flipped.contains(key)) {
      setState(() => _flipped.add(key));
      return;
    }
    if (dir == SwipeDirection.left || todayAnswerOf(slot.payment) != null) {
      setState(() => _flipped.remove(key));
    }
    unawaited(_controller.swipe(dir));
  }

  Future<void> _answer(TodayPayment p, String category, bool always) async {
    final key = p.question.key;
    setState(() => _chosen[key] = (p: p, category: category, always: always));
    await _controller.swipe(SwipeDirection.right);
    // Blocked (another card is on top): the pick is dropped.
    if (mounted && !_answering.contains(key) && !_answered.contains(key)) {
      setState(() => _chosen.remove(key));
    }
  }

  TodayPayment? _live(String key) => ref
      .read(todayPaymentsProvider)
      .value
      ?.where((p) => p.question.key == key)
      .firstOrNull;

  /// The card flew off but nothing was answered: it comes back (same place)
  /// showing the live payment.
  void _returnCard(_Slot slot) {
    final key = slot.payment.question.key;
    final live = _live(key);
    setState(() {
      _chosen.remove(key);
      _flipped.remove(key);
      _deck = [
        for (final s in _deck)
          if (s.key == slot.key) _Slot(live ?? s.payment, s.round + 1) else s,
      ];
    });
  }

  Future<void> _onSwiped(_Slot slot, SwipeDirection dir) async {
    final p = slot.payment;
    final key = p.question.key;
    if (dir == SwipeDirection.left) {
      await ref.read(engineProvider).snoozeToday(p.entry.id);
      if (!mounted) return;
      setState(() {
        _flipped.remove(key);
        _deck = [
          for (final s in _deck)
            if (s.key != slot.key) s,
          _Slot(p, slot.round + 1),
        ];
      });
      return;
    }
    final picked = _chosen[key];
    final asked = picked?.p ?? p;
    final choice = _choiceOf(p)!;
    final live = _live(key);
    if (picked == null &&
        (live == null || todayAnswerOf(live) != choice.category)) {
      _returnCard(slot);
      return;
    }
    _answering.add(key);
    bool applied;
    try {
      applied = await applyToday(
        ref,
        ScaffoldMessenger.of(context),
        asked,
        choice.category,
        choice.always,
      );
    } catch (_) {
      _chosen.remove(key);
      rethrow;
    } finally {
      _answering.remove(key);
    }
    if (!mounted) return;
    if (!applied) {
      _returnCard(slot);
      return;
    }
    setState(() {
      _chosen.remove(key);
      _answered.add(key);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final all = ref.watch(todayPaymentsProvider);
    // Seeding from the empty first read would leave the page with no deck.
    if (ref.watch(firstReadProvider)) {
      return FincyScaffold(body: LoadingState(message: l10n.homeLoading));
    }
    return FincyScaffold(
      body: all.whenKept(
        loading: () => LoadingState(message: l10n.homeLoading),
        error: (_, _) => ErrorState(
          title: l10n.homeErrorTitle,
          message: l10n.homeErrorMessage,
          actionLabel: l10n.homeErrorRetry,
          onAction: () => ref.invalidate(todayPaymentsProvider),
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
        if (!_answered.contains(s.payment.question.key)) s,
    ];
    final colors = context.fincyColors;
    return Column(
      children: [
        _TopBar(answered: _answered.length, total: _total),
        Expanded(
          key: const ValueKey('today-deck'),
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
                final choice = _choiceOf(s.payment);
                return choice == null
                    ? l10n.justPaidPick
                    : s.payment.sorted && choice.category == s.payment.category
                    ? l10n.todayLooksRight
                    : categoryLabel(l10n, choice.category);
              },
              rightIconOf: (s) {
                final choice = _choiceOf(s.payment);
                return choice == null
                    ? Icons.help_outline_rounded
                    : categoryIcon(choice.category);
              },
              rightSubLabel: (s) {
                final choice = _choiceOf(s.payment);
                return choice != null &&
                        choice.always &&
                        !s.payment.sorted &&
                        s.payment.question.rulePattern != null
                    ? l10n.justPaidEveryPayee(
                        s.payment.entry.payeeLabelText(l10n),
                      )
                    : l10n.txnCategoryJustThis;
              },
              canSwipe: _canSwipe,
              blockedHint: (s, dir) => _blockedHint(s, dir, l10n),
              onBlockedAction: _readerBlocked,
              onSwiped: _onSwiped,
              cardBuilder: (context, s) => s.key == open.first.key
                  ? _card(s.payment)
                  : const FincyCard(child: SizedBox.expand()),
              onEmpty: (context) => EmptyState(
                icon: Icons.check_circle_outline,
                title: l10n.todayAllCaughtUp,
                message: l10n.todayAllCaughtUpBody,
                actionLabel: l10n.justPaidBackHome,
                onAction: () =>
                    context.canPop() ? context.pop() : context.go(Routes.home),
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
    );
  }

  Widget _card(TodayPayment p) {
    final key = p.question.key;
    return FullQuestionCard(
      key: ValueKey('card-$key'),
      question: p.question,
      sortedCategory: p.sorted ? p.category : null,
      sortedByYou: sortedByUser(p),
      flipped: _flipped.contains(key),
      onFlip: (flip) =>
          setState(() => flip ? _flipped.add(key) : _flipped.remove(key)),
      always: _always(p),
      onScope: (always) => setState(() => _scope[key] = always),
      onAnswer: (category, always) => _answer(p, category, always),
      onSplit: () => splitFromQuestion(context, p.question),
    );
  }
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
    void close() => context.canPop() ? context.pop() : context.go(Routes.home);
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
            label: l10n.todayCloseLabel,
            excludeSemantics: true,
            onTap: close,
            child: FincyCard(
              key: const ValueKey('today-close'),
              radius: Radii.pill,
              onTap: close,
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
                      key: const ValueKey('today-progress'),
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
}
