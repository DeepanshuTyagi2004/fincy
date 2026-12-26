import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/categories.dart';
import '../../app/providers.dart';
import '../../l10n/gen/app_localizations.dart';
import '../shell/fincy_snack.dart';
import '../splits/split_drawer.dart';
import '../transaction/swipe_to_split.dart' show splitArgsFor;
import '../transaction/entry_display.dart';
import 'sorting_providers.dart';

/// The questions a Full view works on: the Home window, or [period]'s
/// payments, with [also]'s when it has a second span. The one place that
/// chooses, so a deck never mixes them.
StreamProvider<List<CategoryQuestion>> questionsFor(
  QuestionPeriod? period, [
  QuestionPeriod? also,
]) => switch ((period, also)) {
  (null, _) => categoryQuestionsProvider,
  (final p?, null) => periodQuestionsProvider(p),
  (final p?, final a?) => pairQuestionsProvider((period: p, also: a)),
};

/// Answers [q] with [category] and says so with an Undo island.
///
/// "Always" writes a rule for the payee, so every payment of it is sorted;
/// without a [CategoryQuestion.rulePattern] (no payee) it is forced to "just
/// this payment". Undo removes that rule, or clears that one payment's
/// category, which brings the question back.
///
/// [period] is the Full view's period, if it has one, and [also] its second
/// span: the live question is then read from that list.
///
/// [onUndo] runs once Undo has put everything back.
///
/// [q] is the question the user saw when they answered, not a fresh read: the
/// answer applies only to it. "Just this payment" writes [q]'s shown payment,
/// and only while that payment is still one of the live question's payments;
/// otherwise (a newer payment arrived, or a rule sorted it) nothing is
/// written and false comes back, so the caller shows the card again and the
/// user is asked anew. A question that is gone is not answered either.
Future<bool> answerQuestion(
  WidgetRef ref,
  OverlayState overlay,
  CategoryQuestion q,
  String category, {
  required bool always,
  QuestionPeriod? period,
  QuestionPeriod? also,
  VoidCallback? onUndo,
}) async {
  final live = ref
      .read(questionsFor(period, also))
      .value
      ?.where((c) => c.key == q.key)
      .firstOrNull;
  if (live == null) return false;
  final pattern = q.rulePattern;
  final everyPayment = always && pattern != null;
  if (!everyPayment && !live.txnIds.contains(q.shown.id)) return false;
  final engine = ref.read(engineProvider);
  final l10n = AppLocalizations.of(overlay.context);
  final payee = q.shown.payeeLabelText(l10n);
  final name = categoryLabel(l10n, category);
  // Read before the write, so Undo puts back exactly what was there.
  final before = await engine.captureAnswer(
    q.shown.id,
    pattern: everyPayment ? pattern : null,
  );
  if (everyPayment) {
    await engine.upsertRule(pattern, category);
  } else {
    await engine.setCategory(q.shown.id, category);
  }
  showFincyIsland(
    overlay,
    everyPayment
        ? l10n.justPaidAnsweredAlways(payee, name)
        : l10n.justPaidAnsweredOnce(payee, name),
    actionLabel: l10n.justPaidUndo,
    onAction: () async {
      await engine.restoreAnswer(before);
      onUndo?.call();
    },
  );
  return true;
}

/// "Later": the question goes to the back of the stack.
Future<void> snoozeQuestion(WidgetRef ref, CategoryQuestion q) =>
    ref.read(engineProvider).snoozeQuestion(q.key);

/// Why Fincy guessed what it did, for the tag on the card.
String guessWhy(AppLocalizations l10n, CategoryQuestion q) =>
    switch (q.guessReason) {
      GuessReason.shopWord => l10n.justPaidWhyWord(q.guessWord ?? ''),
      GuessReason.person => l10n.justPaidWhyPerson,
      // A company guess is for credits only; a question is about spend.
      GuessReason.none || GuessReason.company => '',
    };

/// Opens a split of the payment [q] shows. The question stays on its card:
/// nothing is answered.
void splitFromQuestion(BuildContext context, CategoryQuestion q) {
  showSplitDrawer(context, splitArgsFor(context, q.shown));
}
