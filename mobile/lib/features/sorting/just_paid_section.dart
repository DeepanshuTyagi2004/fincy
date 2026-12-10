import 'dart:async';
import 'dart:math' as math;

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/categories.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/sorting_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/swipe_deck.dart';
import '../transaction/entry_display.dart';
import 'answer_question.dart';
import 'question_card.dart';
import 'sorting_providers.dart';

/// "Just paid" on Home: the payments Fincy asks about, as a swipe deck of
/// [QuestionCard]s. Right answers with Fincy's guess (and the card's scope),
/// left says "Later". Nothing shows while there are no questions or during
/// the first read.
class JustPaidSection extends ConsumerStatefulWidget {
  const JustPaidSection({super.key, this.padding = EdgeInsets.zero});

  /// Space around the section, only while it shows.
  final EdgeInsetsGeometry padding;

  @override
  ConsumerState<JustPaidSection> createState() => _JustPaidSectionState();
}

class _JustPaidSectionState extends ConsumerState<JustPaidSection> {
  final _controller = SwipeDeckController();

  /// Per question key: the card is turned, and the "every payment" scope.
  final _flipped = <String, bool>{};
  final _scope = <String, bool>{};

  /// An answer picked on the back, waiting for the card to fly off.
  /// It keeps the question the user saw: the answer applies only to that.
  final _pending =
      <String, ({CategoryQuestion q, String category, bool always})>{};

  /// A card sent to the back of the stack gets a new deck key once the new
  /// order arrives, so the deck shows it again.
  final _generation = <String, int>{};
  final _snoozing = <String>{};
  String _order = '';

  /// Natural height of each face of each card, as it reports it.
  final _front = <String, double>{};
  final _back = <String, double>{};

  void _measured(String key, bool back, double height) {
    if (!mounted) return;
    setState(() => (back ? _back : _front)[key] = height);
  }

  Object _keyOf(CategoryQuestion q) => '${q.key}#${_generation[q.key] ?? 0}';

  bool _scopeOf(CategoryQuestion q) => _scope[q.key] ?? q.rulePattern != null;

  CategoryQuestion? _current(String key) => ref
      .read(categoryQuestionsProvider)
      .value
      ?.where((q) => q.key == key)
      .firstOrNull;

  Future<void> _onSwiped(CategoryQuestion q, SwipeDirection dir) async {
    // The list may have changed under the deck: never answer a question that
    // is gone.
    final now = _current(q.key);
    if (now == null) return;
    if (dir == SwipeDirection.left) {
      _snoozing.add(q.key);
      try {
        await snoozeQuestion(ref, now);
      } catch (_) {
        // A failed snooze changes no order: forget it, so the card is not
        // given a new key later, then let the deck spring back.
        _snoozing.remove(q.key);
        rethrow;
      }
      final alone = ref.read(categoryQuestionsProvider).value?.length == 1;
      // The deck marks the card done after this returns; a new key once it
      // has, so the only card comes straight back.
      if (alone) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() => _bump(q.key));
        });
      }
      return;
    }
    final picked = _pending.remove(q.key);
    // The question as the user saw it at the gesture, not the live one: a
    // newer payment may have taken its place on the card since.
    final asked = picked?.q ?? q;
    final category = picked?.category ?? asked.guess;
    if (category == null) return;
    // A guess that changed while the card flew (its category is gone, say) is
    // not what the user said yes to: ask again.
    if (picked == null && now.guess != asked.guess) {
      _returnCard(q.key);
      return;
    }
    final applied = await answerQuestion(
      ref,
      ScaffoldMessenger.of(context),
      asked,
      category,
      always: picked?.always ?? _scopeOf(asked),
    );
    if (!applied) _returnCard(q.key);
  }

  /// The card flew off but nothing was answered: show it again as it is now.
  void _returnCard(String key) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _flipped.remove(key);
        _bump(key);
      });
    });
  }

  void _bump(String key) {
    _snoozing.remove(key);
    _generation[key] = (_generation[key] ?? 0) + 1;
  }

  /// Another card's pick is waiting for its card to fly off.
  bool _waitsForOther(CategoryQuestion q) =>
      _pending.isNotEmpty && !_pending.containsKey(q.key);

  /// A screen-reader Later or Yes the deck refused. The front turns over to
  /// the choices (it has no guess). The back acts like the front: Later sends
  /// the card back, Yes takes the guess, and with no guess the deck says to
  /// pick first.
  void _readerBlocked(CategoryQuestion q, SwipeDirection dir) {
    // A pick is on its way (this card's or another's): the deck is busy.
    if (_pending.isNotEmpty) return;
    if (!(_flipped[q.key] ?? false)) {
      setState(() => _flipped[q.key] = true);
      return;
    }
    if (dir == SwipeDirection.left || q.guess != null) {
      setState(() => _flipped[q.key] = false);
    }
    unawaited(_controller.swipe(dir));
  }

  /// Answers from the card (Yes, or a category on its back): the card flies
  /// off right like a swipe.
  Future<void> _answer(CategoryQuestion q, String category, bool always) async {
    // A pick is already flying: a second tap neither replaces it nor removes
    // it when its own flight ends.
    if (_pending.isNotEmpty) return;
    _pending[q.key] = (q: q, category: category, always: always);
    await _controller.swipe(SwipeDirection.right);
    _pending.remove(q.key);
  }

  /// What the right preview shows for [q]: the pick on its way, else the guess.
  String? _shownCategory(CategoryQuestion q) =>
      _pending[q.key]?.category ?? q.guess;

  @override
  Widget build(BuildContext context) {
    final questions = ref.watch(categoryQuestionsProvider).value;
    if (questions == null || questions.isEmpty) return const SizedBox.shrink();
    final keys = {for (final q in questions) q.key};
    _flipped.removeWhere((k, _) => !keys.contains(k));
    _scope.removeWhere((k, _) => !keys.contains(k));
    _front.removeWhere((k, _) => !keys.contains(k));
    _back.removeWhere((k, _) => !keys.contains(k));
    final order = [for (final q in questions) q.key].join('|');
    if (order != _order) {
      _order = order;
      for (final k in _snoozing.toList()) {
        _bump(k);
      }
    }
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final scale = math.min(
      MediaQuery.textScalerOf(context).scale(1),
      SortingTokens.homeDeckMaxScale,
    );
    // The deck is as tall as the card on show: its measured face, the card's
    // padding and the hint slot under it; the card scrolls past the cap.
    final topKey = questions.first.key;
    final onBack = _flipped[topKey] ?? false;
    final face = (onBack ? _back : _front)[topKey];
    final cap = SortingTokens.homeDeckHeight * scale;
    final height = face == null
        ? cap
        : math.min(cap, face + FincyCard.inset.vertical + Space.minTarget);
    return Padding(
      padding: widget.padding,
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(l10n.justPaidTitle, style: text.titleLarge),
                  ),
                ),
                const SizedBox(width: Space.s12),
                // Wraps under the title rather than overflow on large text.
                Flexible(
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: Space.s8,
                    children: [
                      Text(
                        l10n.justPaidLeft(questions.length),
                        style: text.bodySmall!.copyWith(color: colors.text3),
                      ),
                      _FullView(onTap: () => context.push(Routes.justPaid)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: SortingTokens.sectionGap),
            AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : FincyDurations.m,
              curve: FincyCurves.emphasized,
              height: height,
              child: SwipeDeck<CategoryQuestion>(
                controller: _controller,
                items: questions,
                itemKey: _keyOf,
                rightTone: SwipeTone.accent,
                rightLabel: l10n.justPaidYes,
                rightLabelOf: (q) {
                  final category = _shownCategory(q);
                  return category == null
                      ? l10n.justPaidPick
                      : categoryLabel(l10n, category);
                },
                rightIconOf: (q) {
                  final category = _shownCategory(q);
                  return category == null
                      ? Icons.help_outline_rounded
                      : categoryIcon(category);
                },
                rightSubLabel: (q) =>
                    (_pending[q.key]?.always ?? _scopeOf(q)) &&
                        q.rulePattern != null
                    ? l10n.justPaidEveryPayee(q.shown.payeeLabelText(l10n))
                    : l10n.txnCategoryJustThis,
                leftLabel: l10n.justPaidLater,
                leftSubLabel: (_) => l10n.justPaidBackOfStack,
                // While a pick waits for its card, no other card may answer
                // (with its own guess) in its place.
                canSwipe: (q, dir) =>
                    _pending.containsKey(q.key) ||
                    (_pending.isEmpty &&
                        !(_flipped[q.key] ?? false) &&
                        (dir == SwipeDirection.left || q.guess != null)),
                // "Pick a category first" for a yes with nothing to say yes
                // to; none for a Later, a card with a guess (it is only
                // turned over), or while another card's pick waits.
                blockedHint: (q, dir) =>
                    dir == SwipeDirection.right &&
                        q.guess == null &&
                        !_waitsForOther(q)
                    ? l10n.justPaidPickFirst
                    : null,
                onBlockedAction: _readerBlocked,
                onSwiped: _onSwiped,
                cardBuilder: (context, q) => QuestionCard(
                  question: q,
                  flipped: _flipped[q.key] ?? false,
                  onFlip: (v) => setState(() => _flipped[q.key] = v),
                  always: _scopeOf(q),
                  onScope: (v) => setState(() => _scope[q.key] = v),
                  onMeasured: (back, h) => _measured(q.key, back, h),
                  onOpen: () => context.push(Routes.justPaidOf(q.key)),
                  onAnswer: (category, always) => _answer(q, category, always),
                ),
              ),
            ),
            if (questions.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: Space.s4),
                child: Text(
                  l10n.justPaidSwipeHint,
                  textAlign: TextAlign.center,
                  style: text.bodySmall!.copyWith(color: colors.text3),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// "Full view" with the expand icon: an accent text action, 48 dp tall.
class _FullView extends StatelessWidget {
  const _FullView({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    return Semantics(
      button: true,
      label: l10n.justPaidFullView,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        key: const ValueKey('just-paid-full-view'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(Radii.small),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: Space.minTarget,
            minWidth: Space.minTarget,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  l10n.justPaidFullView,
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge!.copyWith(color: colors.accent),
                ),
              ),
              const SizedBox(width: Space.s4),
              Icon(
                Icons.open_in_full_rounded,
                size: SortingTokens.fullViewIcon,
                color: colors.accent,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
