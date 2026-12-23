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
  VoidCallback? onUndo,
}) async {
  final id = p.entry.id;
  final live = ref
      .read(todayPaymentsProvider)
      .value
      ?.where((t) => t.entry.id == id)
      .firstOrNull;
  if (live == null) return false;
  final chosen = yes ? p.entry.pick : category;
  if (chosen == null) return false;
  final engine = ref.read(engineProvider);
  final l10n = AppLocalizations.of(messenger.context);
  final payee = p.entry.payeeLabelText(l10n);
  final name = categoryLabel(l10n, chosen);
  // Read before the write, so Undo puts back exactly what was there.
  final before = await engine.captureAnswer(
    id,
    pattern: _writeOf(p, chosen, always) == TodayWrite.rule
        ? p.question.rulePattern
        : null,
  );
  final how = await writeTodayAnswer(engine, p, chosen, always: always);
  Future<void> undo() async {
    await engine.restoreAnswer(before);
    onUndo?.call();
  }

  if (how == TodayWrite.confirmed) {
    showFincySnack(
      messenger,
      l10n.todayAnsweredYes(payee, name),
      actionLabel: l10n.justPaidUndo,
      onAction: undo,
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
    onAction: undo,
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

/// How the answer [category] (a category or a pick) for [p] is written:
/// confirming what the payment is already sorted into only marks it handled;
/// else, with [always] and a payee, it is a rule; else it is this payment's
/// own category.
TodayWrite _writeOf(TodayPayment p, String category, bool always) {
  if (p.sorted && category == p.entry.pick) return TodayWrite.confirmed;
  return always && p.question.rulePattern != null
      ? TodayWrite.rule
      : TodayWrite.once;
}

/// Writes the answer [category] for the today payment [p] as [_writeOf] says,
/// the one write behind a deck swipe and a notification's Yes.
Future<TodayWrite> writeTodayAnswer(
  FincyEngine engine,
  TodayPayment p,
  String category, {
  required bool always,
}) async {
  final id = p.entry.id;
  final how = _writeOf(p, category, always);
  switch (how) {
    case TodayWrite.confirmed:
      await engine.markHandled(id, HandledHow.yes);
    case TodayWrite.rule:
      await engine.upsertRule(
        p.question.rulePattern!,
        category,
        handledTxnId: id,
      );
    case TodayWrite.once:
      await engine.setCategory(id, category);
  }
  return how;
}

/// What a right swipe or **Yes** says yes to: the pick the payment is sorted
/// into (so its subcategory stays), else Fincy's guess; null when there is
/// neither.
String? todayAnswerOf(TodayPayment p) =>
    p.sorted ? p.entry.pick : p.question.guess;

/// [answerToday] with a picked [category] (the Yes pill of a sorted payment
/// picks its own category: that is a plain confirm).
Future<bool> applyToday(
  WidgetRef ref,
  ScaffoldMessengerState messenger,
  TodayPayment p,
  String category,
  bool always, {
  VoidCallback? onUndo,
}) => answerToday(
  ref,
  messenger,
  p,
  category: category,
  always: always,
  yes: p.sorted && category == p.entry.pick,
  onUndo: onUndo,
);

/// Whether the payment shows as sorted by the user ([CategorySource.userTxn]
/// or [CategorySource.userRule]) rather than by Fincy.
bool sortedByUser(TodayPayment p) =>
    p.source == CategorySource.userTxn || p.source == CategorySource.userRule;
