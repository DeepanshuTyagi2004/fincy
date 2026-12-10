import 'dart:async';
import 'dart:math' as math;

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/sorting_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/swipe_deck.dart';
import '../sorting/answer_question.dart' show splitFromQuestion;
import '../sorting/question_card.dart';
import '../transaction/entry_display.dart';
import 'answer_today.dart';
import 'today_providers.dart';

/// "Today's transactions" on Home: today's payments as a swipe deck of the
/// Just paid [QuestionCard]s. Right says yes (to Fincy's guess, or to the
/// category it already sorted the payment into), left says "Later". Nothing
/// shows while there are none or during the first read. A tap on a card opens
/// the Full view at that payment.
class TodaySection extends ConsumerStatefulWidget {
  const TodaySection({super.key, this.padding = EdgeInsets.zero});

  /// Space around the section, only while it shows.
  final EdgeInsetsGeometry padding;

  @override
  ConsumerState<TodaySection> createState() => _TodaySectionState();
}

typedef _Pick = ({TodayPayment p, String category, bool always});

class _TodaySectionState extends ConsumerState<TodaySection> {
  final _controller = SwipeDeckController();
  final _flipped = <String, bool>{};
  final _scope = <String, bool>{};

  /// An answer picked on the card, waiting for it to fly off. It keeps the
  /// payment the user saw: the answer applies only to that.
  final _pending = <String, _Pick>{};

  /// A card sent to the back of the stack gets a new deck key once the new
  /// order arrives, so the deck shows it again.
  final _generation = <String, int>{};
  final _snoozing = <String>{};
  String _order = '';
  final _front = <String, double>{};
  final _back = <String, double>{};

  void _measured(String key, bool back, double height) {
    if (!mounted) return;
    setState(() => (back ? _back : _front)[key] = height);
  }

  Object _keyOf(TodayPayment p) =>
      '${p.question.key}#${_generation[p.question.key] ?? 0}';

  bool _scopeOf(TodayPayment p) =>
      _scope[p.question.key] ?? p.question.rulePattern != null;

  TodayPayment? _current(String key) => ref
      .read(todayPaymentsProvider)
      .value
      ?.where((p) => p.question.key == key)
      .firstOrNull;

  Future<void> _onSwiped(TodayPayment p, SwipeDirection dir) async {
    final key = p.question.key;
    final now = _current(key);
    if (now == null) return;
    if (dir == SwipeDirection.left) {
      _snoozing.add(key);
      try {
        await ref.read(engineProvider).snoozeToday(p.entry.id);
      } catch (_) {
        _snoozing.remove(key);
        rethrow;
      }
      // The deck marks the card done after this returns; a new key once it
      // has, so the only card comes straight back.
      if (ref.read(todayPaymentsProvider).value?.length == 1) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() => _bump(key));
        });
      }
      return;
    }
    final picked = _pending.remove(key);
    final asked = picked?.p ?? p;
    final category = picked?.category ?? todayAnswerOf(asked);
    if (category == null) return;
    // An answer that changed while the card flew (a rule sorted the payment,
    // say) is not what the user said yes to: ask again.
    if (picked == null && todayAnswerOf(now) != category) {
      _returnCard(key);
      return;
    }
    // The payment is live (checked above, in the same step), so this writes.
    await applyToday(
      ref,
      ScaffoldMessenger.of(context),
      asked,
      category,
      picked?.always ?? _scopeOf(asked),
    );
  }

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

  bool _waitsForOther(TodayPayment p) =>
      _pending.isNotEmpty && !_pending.containsKey(p.question.key);

  /// A screen-reader Later or Yes the deck refused: see the Just paid deck.
  void _readerBlocked(TodayPayment p, SwipeDirection dir) {
    final key = p.question.key;
    if (_pending.isNotEmpty) return;
    if (!(_flipped[key] ?? false)) {
      setState(() => _flipped[key] = true);
      return;
    }
    if (dir == SwipeDirection.left || todayAnswerOf(p) != null) {
      setState(() => _flipped[key] = false);
    }
    unawaited(_controller.swipe(dir));
  }

  Future<void> _answer(TodayPayment p, String category, bool always) async {
    final key = p.question.key;
    _pending[key] = (p: p, category: category, always: always);
    await _controller.swipe(SwipeDirection.right);
    _pending.remove(key);
  }

  @override
  Widget build(BuildContext context) {
    final payments = ref.watch(todayPaymentsProvider).value;
    if (payments == null || payments.isEmpty) return const SizedBox.shrink();
    final keys = {for (final p in payments) p.question.key};
    for (final m in [_flipped, _scope, _front, _back]) {
      m.removeWhere((k, _) => !keys.contains(k));
    }
    final order = [for (final p in payments) p.question.key].join('|');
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
    final topKey = payments.first.question.key;
    final onBack = _flipped[topKey] ?? false;
    final face = (onBack ? _back : _front)[topKey];
    final cap = SortingTokens.homeDeckHeight * scale;
    final height = face == null
        ? cap
        : math.min(cap, face + FincyCard.inset.vertical + Space.minTarget);
    final total = Paise(
      payments.fold<int>(0, (sum, p) => sum + p.entry.amount.value),
    );
    final amount = AmountMask.of(context) ? maskedAmount : formatRupees(total);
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
                    child: Text(l10n.todayTitle, style: text.titleLarge),
                  ),
                ),
                const SizedBox(width: Space.s12),
                Flexible(
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: Space.s8,
                    children: [
                      Text(
                        l10n.todayCount(payments.length, amount),
                        style: text.bodySmall!.copyWith(color: colors.text3),
                      ),
                      _FullView(
                        onTap: () => context.push(
                          Routes.today,
                          extra: payments.first.entry.id,
                        ),
                      ),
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
              child: SwipeDeck<TodayPayment>(
                controller: _controller,
                items: payments,
                itemKey: _keyOf,
                rightTone: SwipeTone.accent,
                rightLabel: l10n.justPaidYes,
                rightLabelOf: (p) => p.sorted
                    ? l10n.todayLooksRight
                    : p.question.guess == null
                    ? l10n.justPaidPick
                    : categoryLabel(l10n, p.question.guess!),
                rightIconOf: (p) => todayAnswerOf(p) == null
                    ? Icons.help_outline_rounded
                    : categoryIcon(todayAnswerOf(p)!),
                rightSubLabel: (p) =>
                    !p.sorted && _scopeOf(p) && p.question.rulePattern != null
                    ? l10n.justPaidEveryPayee(p.entry.payeeLabelText(l10n))
                    : l10n.txnCategoryJustThis,
                leftLabel: l10n.justPaidLater,
                leftSubLabel: (_) => l10n.justPaidBackOfStack,
                canSwipe: (p, dir) =>
                    _pending.containsKey(p.question.key) ||
                    (_pending.isEmpty &&
                        !(_flipped[p.question.key] ?? false) &&
                        (dir == SwipeDirection.left ||
                            todayAnswerOf(p) != null)),
                blockedHint: (p, dir) =>
                    dir == SwipeDirection.right &&
                        todayAnswerOf(p) == null &&
                        !_waitsForOther(p)
                    ? l10n.justPaidPickFirst
                    : null,
                onBlockedAction: _readerBlocked,
                onSwiped: _onSwiped,
                cardBuilder: (context, p) {
                  final key = p.question.key;
                  return GestureDetector(
                    behavior: HitTestBehavior.deferToChild,
                    onTap: () => context.push(Routes.today, extra: p.entry.id),
                    child: QuestionCard(
                      question: p.question,
                      sortedCategory: p.sorted ? p.category : null,
                      sortedByYou: sortedByUser(p),
                      flipped: _flipped[key] ?? false,
                      onFlip: (v) => setState(() => _flipped[key] = v),
                      always: _scopeOf(p),
                      onScope: (v) => setState(() => _scope[key] = v),
                      onMeasured: (back, h) => _measured(key, back, h),
                      onAnswer: (category, always) =>
                          _answer(p, category, always),
                      onSplit: () => splitFromQuestion(context, p.question),
                    ),
                  );
                },
              ),
            ),
            if (payments.length > 1)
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
        key: const ValueKey('today-full-view'),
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
