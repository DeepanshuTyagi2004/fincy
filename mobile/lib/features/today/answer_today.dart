import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/categories.dart';
import '../../app/providers.dart';
import '../../l10n/gen/app_localizations.dart';
import '../shell/fincy_snack.dart';
import '../transaction/entry_display.dart';
import 'today_providers.dart';

/// Answers the today payment [p] and says so with an Undo snack.
///
/// [yes] confirms a payment that is already sorted: it is only marked handled.
/// Otherwise [category] is applied: "always" (with a payee) writes a rule and
/// marks the payment handled in one step, else just this payment gets the
/// category (which marks it handled too). Undo reverses exactly that.
///
/// Like `answerQuestion`, nothing is written, and false comes back, when [p]
/// is no longer one of today's live payments (a rule or another screen dealt
/// with it meanwhile): the caller shows the card again.
Future<bool> answerToday(
  WidgetRef ref,
  ScaffoldMessengerState messenger,
  TodayPayment p, {
  String? category,
  bool always = true,
  // Only picks the category (the payment's own); [writeTodayAnswer] decides
  // between confirming and setting it.
  bool yes = false,
}) async {
  final id = p.entry.id;
  final live = ref
      .read(todayPaymentsProvider)
      .value
      ?.where((t) => t.entry.id == id)
      .firstOrNull;
  if (live == null) return false;
  final chosen = yes ? p.category : category;
  if (chosen == null) return false;
  final engine = ref.read(engineProvider);
  final l10n = AppLocalizations.of(messenger.context);
  final payee = p.entry.payeeLabelText(l10n);
  final name = categoryLabel(l10n, chosen);
  final how = await writeTodayAnswer(engine, p, chosen, always: always);
  final pattern = p.question.rulePattern;
  if (how == TodayWrite.confirmed) {
    showFincySnack(
      messenger,
      l10n.todayAnsweredYes(payee, name),
      actionLabel: l10n.justPaidUndo,
      onAction: () => engine.clearHandled(id),
    );
    return true;
  }
  final everyPayment = how == TodayWrite.rule;
  showFincySnack(
    messenger,
    everyPayment
        ? l10n.justPaidAnsweredAlways(payee, name)
        : l10n.justPaidAnsweredOnce(payee, name),
    actionLabel: l10n.justPaidUndo,
    onAction: () => everyPayment
        ? engine.removeRule(pattern!, handledTxnId: id)
        : engine.clearCategory(id),
  );
  return true;
}

/// How [writeTodayAnswer] wrote an answer.
enum TodayWrite {
  /// The payment was already sorted into the category: only marked handled.
  confirmed,

  /// A rule for the payee was written and the payment marked handled.
  rule,

  /// Just this payment got the category (which marks it handled too).
  once,
}

/// Writes the answer [category] for the today payment [p], the one write
/// behind a deck swipe and a notification's Yes: confirming the category the
/// payment is already sorted into only marks it handled; else, with [always]
/// and a payee, a rule is written (and the payment marked handled); else just
/// this payment gets the category.
Future<TodayWrite> writeTodayAnswer(
  FincyEngine engine,
  TodayPayment p,
  String category, {
  required bool always,
}) async {
  final id = p.entry.id;
  if (p.sorted && category == p.category) {
    await engine.markHandled(id, HandledHow.yes);
    return TodayWrite.confirmed;
  }
  final pattern = p.question.rulePattern;
  if (always && pattern != null) {
    await engine.upsertRule(pattern, category, handledTxnId: id);
    return TodayWrite.rule;
  }
  await engine.setCategory(id, category);
  return TodayWrite.once;
}

/// What a right swipe or **Yes** says yes to: the category the payment is
/// sorted into, else Fincy's guess; null when there is neither.
String? todayAnswerOf(TodayPayment p) =>
    p.sorted ? p.category : p.question.guess;

/// [answerToday] with a picked [category] (the Yes pill of a sorted payment
/// picks its own category: that is a plain confirm).
Future<bool> applyToday(
  WidgetRef ref,
  ScaffoldMessengerState messenger,
  TodayPayment p,
  String category,
  bool always,
) => answerToday(
  ref,
  messenger,
  p,
  category: category,
  always: always,
  yes: p.sorted && category == p.category,
);

/// Whether the payment shows as sorted by the user ([CategorySource.userTxn]
/// or [CategorySource.userRule]) rather than by Fincy.
bool sortedByUser(TodayPayment p) =>
    p.source == CategorySource.userTxn || p.source == CategorySource.userRule;
