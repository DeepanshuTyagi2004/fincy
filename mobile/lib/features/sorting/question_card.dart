import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/format.dart' show AmountSign;
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/sorting_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/flip_card.dart';
import '../transaction/entry_display.dart';
import '../transaction/txn_tile.dart';
import 'compact_category_back.dart';
import 'measure_size.dart';
import 'question_parts.dart';
import 'question_when.dart';

/// The Home "Just paid" card: the payment, Fincy's guess and the Change / Yes
/// pills. Change flips it to the [CompactCategoryBack]. The parent keeps
/// [flipped] and the "every payment" scope ([always]); answering (Yes or a
/// category on the back) calls [onAnswer]. The face that is not showing takes
/// no taps.
class QuestionCard extends ConsumerWidget {
  const QuestionCard({
    super.key,
    required this.question,
    required this.flipped,
    required this.onFlip,
    required this.always,
    required this.onScope,
    required this.onAnswer,
    this.onSplit,
    this.onMeasured,
    this.onOpen,
    this.sortedCategory,
    this.sortedByYou = false,
  });

  final CategoryQuestion question;
  final bool flipped;
  final ValueChanged<bool> onFlip;
  final bool always;
  final ValueChanged<bool> onScope;
  final void Function(String category, bool always) onAnswer;

  /// Taps **Split this**: starts a split of the payment shown.
  final VoidCallback? onSplit;

  /// A payment that is already sorted (Today's transactions): the card shows
  /// this category as sorted, and Yes confirms it ("Looks right").
  final String? sortedCategory;
  final bool sortedByYou;

  /// Reports the natural height of the face on show (`back` says which), so
  /// the parent can size the card to it.
  final void Function(bool back, double height)? onMeasured;

  /// A tap on the front (not the pills) opens this question in Full view.
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final q = question;
    final e = q.shown;
    final now = ref.watch(nowProvider);
    final when = questionWhen(l10n, e.occurredAt, now);
    final method = e.methodLabel(l10n);
    final sub = q.count > 1
        ? l10n.justPaidSubLineMany(e.bank, method, when, q.count)
        : l10n.justPaidSubLine(e.bank, method, when);
    final guess = sortedCategory ?? q.guess;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final pills = AnswerPills(
      hasGuess: guess != null,
      sorted: sortedCategory != null,
      onChange: () => onFlip(true),
      onYes: () => onAnswer(guess!, always && q.rulePattern != null),
      onSplit: onSplit,
    );
    final guessBlock = GuessBlock(
      question: q,
      sortedCategory: sortedCategory,
      sortedByYou: sortedByYou,
    );
    final front = SingleChildScrollView(
      padding: FincyCard.inset,
      child: MeasureHeight(
        onHeight: (h) => onMeasured?.call(false, h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, box) => Row(
                children: [
                  ExcludeSemantics(child: TxnTile(entry: e)),
                  const SizedBox(width: Space.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          e.payeeLabelText(l10n),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleMedium,
                        ),
                        const SizedBox(height: SortingTokens.lineGap),
                        Text(
                          sub,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall!.copyWith(color: colors.text2),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: Space.s12),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: box.maxWidth * Sizes.rowTrailingShare,
                    ),
                    child: AmountText(
                      e.amount,
                      sign: AmountSign.spend,
                      color: colors.spend,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.s12),
            Divider(height: 1, thickness: 1, color: colors.line),
            const SizedBox(height: Space.s12),
            // One row while the guess keeps room beside the pills; else the
            // pills drop under it (large text, or a narrow card).
            LayoutBuilder(
              builder: (context, box) {
                // The pill tokens measure two pills; Split adds a third.
                final pillsWidth =
                    (SortingTokens.pillsFixed +
                        SortingTokens.pillsPerScale * scale) *
                    (onSplit == null ? 1 : SortingTokens.threePillShare);
                final stacked =
                    scale >= SortingTokens.bigText ||
                    box.maxWidth - pillsWidth - Space.s8 <
                        SortingTokens.guessMinWidth;
                return stacked
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          guessBlock,
                          const SizedBox(height: Space.s8),
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: pills,
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          Expanded(child: guessBlock),
                          const SizedBox(width: Space.s8),
                          pills,
                        ],
                      );
              },
            ),
          ],
        ),
      ),
    );
    final back = SingleChildScrollView(
      padding: FincyCard.inset,
      child: MeasureHeight(
        onHeight: (h) => onMeasured?.call(true, h),
        child: CompactCategoryBack(
          question: q,
          now: now,
          always: always,
          onScope: onScope,
          onBack: () => onFlip(false),
          onAnswer: onAnswer,
        ),
      ),
    );
    return Semantics(
      customSemanticsActions: {
        CustomSemanticsAction(label: l10n.justPaidActionChange): () =>
            onFlip(true),
      },
      child: FlipCard(
        showBack: flipped,
        // Both faces measured up front: a flip resizes the deck once, to the
        // other face's height, from its first frame.
        keepHidden: true,
        front: SizedBox.expand(
          child: Semantics(
            onTapHint: l10n.justPaidOpenHint,
            child: GestureDetector(
              onTap: onOpen,
              child: FincyCard(child: front),
            ),
          ),
        ),
        back: SizedBox.expand(child: FincyCard(child: back)),
      ),
    );
  }
}
