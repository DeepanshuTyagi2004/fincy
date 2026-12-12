import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart' show Brightness, Color;

import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../app/theme/fincy_colors.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../platform/contract.g.dart';
import '../today/answer_today.dart';
import '../transaction/entry_display.dart';

/// The notification text for [show], the unhandled payments of today.
///
/// [newIds] are the payments to post now: only they get their own
/// notification, while every payment of [show] is a line of the group summary.
/// [masked] swaps each amount for [maskedAmount], as Home does. [now] (UTC)
/// picks the group's IST date and when the group clears itself.
AlertBatchMsg buildAlertBatch(
  AppLocalizations l10n,
  List<TodayPayment> show,
  Set<int> newIds, {
  required bool masked,
  required DateTime now,
}) {
  String amountOf(Paise amount) =>
      masked ? maskedAmount : formatRupees(amount, sign: AmountSign.spend);

  String titleOf(LedgerEntry e) =>
      l10n.alertTitle(amountOf(e.amount), e.payeeLabelText(l10n));

  // Summary lines keep the compact "amount · payee" form.
  String lineOf(LedgerEntry e) =>
      '${amountOf(e.amount)} · ${e.payeeLabelText(l10n)}';

  final total = Paise(show.fold(0, (sum, p) => sum + p.entry.amount.value));
  final ist = istNow(now);
  final day = '${ist.year}-${_two(ist.month)}-${_two(ist.day)}';
  return AlertBatchMsg(
    alerts: [
      for (final p in show)
        if (newIds.contains(p.entry.id))
          PaymentAlertMsg(
            txnId: p.entry.id,
            title: titleOf(p.entry),
            body: _bodyOf(l10n, p),
            splitLabel: l10n.alertSplit,
            changeLabel: l10n.alertChangeCategory,
            occurredAtMillis: p.entry.occurredAt.millisecondsSinceEpoch,
            subText: _categoryTextOf(l10n, p),
            badgeLetter: _badgeLetterOf(p.entry),
            badgeArgb: _badgeColorOf(p).toARGB32(),
            // Hidden amounts stay hidden before the app lock: no header text.
            amountPaise: masked ? 0 : p.entry.amount.value,
            payee: masked ? '' : p.entry.payeeLabelText(l10n),
            acceptLabel: _acceptLabelOf(l10n, p),
            acceptCategory: todayAnswerOf(p),
          ),
    ],
    groupKey: 'payments-$day',
    summaryTitle: l10n.alertSummaryTitle(
      show.length,
      masked ? maskedAmount : formatRupees(total),
    ),
    summaryLines: [for (final p in show) lineOf(p.entry)],
    publicText: l10n.alertPublicText,
    channelName: l10n.alertChannelName,
    clearAtMillis: nextIstMidnightUtc(now).millisecondsSinceEpoch,
    swipeAcceptHint: l10n.alertSwipeAccept,
    swipeDismissHint: l10n.alertSwipeDismiss,
  );
}

/// Sorted, guessed or neither: the time is in the notification header.
String _bodyOf(AppLocalizations l10n, TodayPayment p) {
  final answer = todayAnswerOf(p);
  if (answer == null) return l10n.alertNotSorted;
  final label = categoryLabel(l10n, answer);
  return p.sorted ? l10n.alertSortedAs(label) : l10n.alertLooksLike(label);
}

/// The Yes button: only when there is a category to say yes to.
String? _acceptLabelOf(AppLocalizations l10n, TodayPayment p) {
  final answer = todayAnswerOf(p);
  return answer == null ? null : l10n.alertYes(categoryLabel(l10n, answer));
}

String _categoryTextOf(AppLocalizations l10n, TodayPayment p) {
  final answer = todayAnswerOf(p);
  return answer == null ? '' : categoryLabel(l10n, answer);
}

/// The payee's first letter, upper-case; the rupee sign with no payee.
String _badgeLetterOf(LedgerEntry e) {
  final name = e.payee?.trim() ?? '';
  if (name.isEmpty) return '₹';
  // Upper-case first: 'ß' becomes "SS", of which the badge keeps one letter.
  return String.fromCharCode(name.toUpperCase().runes.first);
}

/// The category's colour for the light theme (the notification is drawn once,
/// for both themes); the accent when the category has none.
Color _badgeColorOf(TodayPayment p) {
  final answer = todayAnswerOf(p);
  final colour = answer == null
      ? null
      : categoryColorIn(Brightness.light, answer);
  return colour ?? FincyColors.light.accent;
}

String _two(int n) => n.toString().padLeft(2, '0');
