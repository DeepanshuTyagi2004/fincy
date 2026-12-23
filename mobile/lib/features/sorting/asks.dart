import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../l10n/gen/app_localizations.dart';
import '../balance/balance_gaps.dart';
import '../linked/link_suggestion_card.dart' show linkNet, linkNetReadout;
import '../linked/linked_providers.dart';
import '../transaction/category_sheet.dart';
import 'answer_question.dart';
import 'question_when.dart';
import 'sorting_providers.dart';

/// One thing Fincy asks about: a payment to sort, payments that look like one,
/// or money that moved without a message.
sealed class Ask {
  const Ask();

  /// Stable while the question is the same one.
  String get key;

  /// The payment (or gap) whose dealt colour the card wears.
  String get dealKey;
}

class PaymentAsk extends Ask {
  const PaymentAsk(this.question);

  final CategoryQuestion question;

  // A newer payment of the same payee is a new card.
  @override
  String get key => '${question.key}#${question.shown.id}';

  @override
  String get dealKey => 'payment:${question.shown.id}';
}

class LinkAsk extends Ask {
  const LinkAsk(this.suggestion);

  final LinkSuggestion suggestion;

  @override
  String get key => 'link#${suggestion.id}#${suggestion.members.length}';

  @override
  String get dealKey => 'payment:${suggestion.members.last.id}';
}

class GapAsk extends Ask {
  const GapAsk(this.gap);

  final BalanceGap gap;

  @override
  String get key => 'gap#${gap.fromEventId}#${gap.toEventId}';

  @override
  String get dealKey => key;
}

/// Everything Home asks today: payments to sort (engine order), then linked
/// payments, then balance gaps. Each part is empty until its read is settled.
/// Read by the widget itself, not through a provider between: a derived
/// provider resuming under a returning screen rebuilds during a build.
List<Ask> watchAsks(WidgetRef ref) => [
  for (final q
      in ref.watch(categoryQuestionsProvider).value ??
          const <CategoryQuestion>[])
    PaymentAsk(q),
  for (final s
      in ref.watch(linkSuggestionsProvider).value ?? const <LinkSuggestion>[])
    LinkAsk(s),
  for (final g in ref.watch(balanceGapsProvider).value ?? const <BalanceGap>[])
    GapAsk(g),
];

/// An amount, hidden where Home hides amounts.
String askMoney(BuildContext context, Paise amount) =>
    AmountMask.of(context) ? maskedAmount : formatRupees(amount);

/// "₹640 for groceries?", or "₹660, what was it?" with no guess.
String askTitle(BuildContext context, CategoryQuestion q) {
  final l10n = AppLocalizations.of(context);
  final amount = askMoney(context, q.shown.amount);
  final guess = q.guess;
  return guess == null
      ? l10n.askTitleNoGuess(amount)
      : l10n.askTitle(amount, categoryLabel(l10n, guess).toLowerCase());
}

/// "Yes, groceries" on the button that takes Fincy's guess.
String askYes(AppLocalizations l10n, String category) =>
    l10n.askYesCategory(categoryLabel(l10n, category).toLowerCase());

/// When it was paid, how many payments wait, and why Fincy guessed.
String askDetail(AppLocalizations l10n, CategoryQuestion q, DateTime now) => [
  questionWhen(l10n, q.shown.occurredAt, now),
  if (q.count > 1) l10n.askPayments(q.count),
  if (q.guess == null) l10n.justPaidNoGuess else guessWhy(l10n, q),
].where((part) => part.isNotEmpty).join(' · ');

/// The category sheet for [q]: the choice and its scope, or null.
/// Just paid passes [why] and [onSplit] for the search-first sheet.
Future<CategoryChoice?> pickCategory(
  BuildContext context,
  CategoryQuestion q, {
  String? why,
  VoidCallback? onSplit,
}) => showCategorySheet(
  context,
  q.shown,
  guess: q.guess,
  always: q.rulePattern != null,
  why: why,
  onSplit: onSplit,
);

/// "Count these as one? Net ₹600 received.", without the net where Home hides
/// amounts.
String askLinkBody(BuildContext context, LinkSuggestion s) {
  final l10n = AppLocalizations.of(context);
  final (net, direction) = linkNet(s.members);
  return l10n.askLinkBody(
    AmountMask.of(context)
        ? maskedAmount
        : linkNetReadout(l10n, net, direction),
  );
}
