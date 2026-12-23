import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';

import '../../app/theme/sorting_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/flip_card.dart';
import '../transaction/entry_display.dart';
import '../transaction/payment_detail_parts.dart';
import 'full_category_back.dart';
import 'question_parts.dart';

/// A Just paid question at Full view size. The front is the payment in full
/// (hero, details, original SMS, the payee's month) with the guess and three
/// equal pills pinned under it; **Change** flips it to the full category
/// picker. [always] is the scope ("every payment to the payee") the page
/// keeps for this question; [onScope] changes it; [onAnswer] gets the picked
/// category with the scope that applies (no payee, always false).
class FullQuestionCard extends StatelessWidget {
  const FullQuestionCard({
    super.key,
    required this.question,
    required this.flipped,
    required this.onFlip,
    required this.always,
    required this.onScope,
    required this.onAnswer,
    this.onSplit,
    this.sortedCategory,
    this.sortedByYou = false,
  });

  final CategoryQuestion question;
  final bool flipped;
  final ValueChanged<bool> onFlip;
  final bool always;
  final ValueChanged<bool> onScope;
  final void Function(String category, bool always) onAnswer;

  /// Taps **Split**: starts a split of the payment shown.
  final VoidCallback? onSplit;

  /// A payment that is already sorted (Today's transactions): see
  /// [QuestionCard.sortedCategory].
  final String? sortedCategory;
  final bool sortedByYou;

  bool get _every => always && question.rulePattern != null;

  @override
  Widget build(BuildContext context) {
    final q = question;
    return FlipCard(
      showBack: flipped,
      front: FincyCard(
        padding: const EdgeInsets.all(Space.s16),
        child: _front(context),
      ),
      back: FullCategoryBack(
        question: q,
        always: always,
        onScope: onScope,
        onBack: () => onFlip(false),
        onPick: (category) => onAnswer(category, _every),
        sorted: sortedCategory,
      ),
    );
  }

  /// The payment, then the guess and pills pinned under it. With very big
  /// text the pinned part alone could fill the card, so the whole front
  /// scrolls instead.
  Widget _front(BuildContext context) {
    final q = question;
    final guess = sortedCategory ?? q.guess;
    final detail = Column(
      children: [
        PaymentHero(entry: q.shown, showPills: false),
        const SizedBox(height: Space.s16),
        PaymentDetailRows(entry: q.shown, compact: true),
        ViewOriginalSms(entry: q.shown),
        if (q.shown.payee != null) ...[
          const SizedBox(height: Space.s12),
          PayeeMonth(entry: q.shown),
        ],
      ],
    );
    final pinned = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: Space.s16),
        GuessBlock(
          question: q,
          large: true,
          sortedCategory: sortedCategory,
          sortedByYou: sortedByYou,
        ),
        const SizedBox(height: Space.s12),
        AnswerPills(
          large: true,
          hasGuess: guess != null,
          sorted: sortedCategory != null,
          onChange: () => onFlip(true),
          onYes: () => onAnswer(guess!, _every),
          onSplit: onSplit,
        ),
      ],
    );
    final big =
        MediaQuery.textScalerOf(context).scale(1) >= SortingTokens.bigText;
    return big
        ? SingleChildScrollView(child: Column(children: [detail, pinned]))
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: SingleChildScrollView(child: detail)),
              pinned,
            ],
          );
  }
}
