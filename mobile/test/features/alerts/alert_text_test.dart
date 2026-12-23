import 'package:fincy/app/categories.dart';
import 'package:fincy/app/theme/category_tokens.dart';
import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/features/alerts/alert_text.dart';
import 'package:fincy/features/transaction/entry_display.dart';
import 'package:fincy/l10n/gen/app_localizations_en.dart';
import 'package:fincy/platform/contract.g.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';
import '../../support/shell_harness.dart' show fixtureSms;
import 'alerts_harness.dart';

void main() {
  final l10n = AppLocalizationsEn();

  test('title, body, summary, group key and midnight', () async {
    final rig = await openRig(todaySms([5, 6]));
    final plan = await rig.engine.alertPlan(now: () => alertsNow);
    final first = plan.show.first.entry;
    final batch = buildAlertBatch(
      l10n,
      plan.show,
      {first.id},
      masked: false,
      now: alertsNow,
    );
    expect(batch.alerts, hasLength(1));
    final a = batch.alerts.single;
    expect(a.txnId, first.id);
    expect(a.title, startsWith('−₹'));
    expect(a.title, contains(' to '));
    expect(a.body, matches(r'^Looks like .+'));
    expect(a.subText, isNotEmpty);
    expect(a.badgeArgb, FincyColors.light.accent.toARGB32());
    expect(a.occurredAtMillis, first.occurredAt.millisecondsSinceEpoch);
    expect(a.splitLabel, 'Split');
    expect(a.changeLabel, 'Change category');
    expect(batch.summaryLines, hasLength(2));
    expect(batch.summaryLines.first, contains(' · '));
    expect(batch.summaryTitle, startsWith('2 payments today · ₹'));
    expect(batch.publicText, 'New payment');
    expect(batch.channelName, 'Payment alerts');
    expect(batch.swipeAcceptHint, 'Swipe to accept');
    expect(batch.swipeDismissHint, 'Swipe to dismiss');
    expect(batch.groupKey, 'payments-2026-12-10');
    // Next IST midnight: 2026-12-11 00:00 IST.
    expect(
      batch.clearAtMillis,
      DateTime.utc(2026, 12, 10, 18, 30).millisecondsSinceEpoch,
    );
  });

  test('a sorted payment shows its category; one payment says so', () async {
    final rig = await openRig([
      fixtureSms('hdfc_upi_sent', receivedAt: DateTime.utc(2026, 12, 10, 5)),
    ]);
    final plan = await rig.engine.alertPlan(now: () => alertsNow);
    final p = plan.show.single;
    expect(p.sorted, true);
    final batch = buildAlertBatch(
      l10n,
      plan.show,
      {p.entry.id},
      masked: false,
      now: alertsNow,
    );
    final a = batch.alerts.single;
    expect(a.body, 'Sorted as ${categoryLabel(l10n, p.entry.pick)}');
    expect(a.subText, categoryLabel(l10n, p.entry.pick));
    expect(batch.summaryTitle, startsWith('1 payment today · ₹'));
  });

  test('masked amounts hide the amount and the total', () async {
    final rig = await openRig(todaySms([5, 6]));
    final plan = await rig.engine.alertPlan(now: () => alertsNow);
    final batch = buildAlertBatch(
      l10n,
      plan.show,
      {for (final p in plan.show) p.entry.id},
      masked: true,
      now: alertsNow,
    );
    expect(batch.alerts.first.title, startsWith('₹ •••• to '));
    expect(batch.summaryTitle, '2 payments today · ₹ ••••');
    expect(batch.summaryLines.every((l) => l.startsWith('₹ ••••')), true);
    expect(batch.alerts, hasLength(2));
  });

  group('hand-built payments', () {
    TodayPayment payment({
      String? payee = 'swiggy',
      String? guess,
      CategorySource source = CategorySource.none,
      String category = 'other',
    }) {
      final e = entry(
        counterparty: payee,
        category: category,
        categorySource: source,
      );
      return TodayPayment(
        question: CategoryQuestion(
          key: 'txn:1',
          rulePattern: payee,
          txnIds: const [1],
          shown: e,
          count: 1,
          totalPaise: e.amount.value,
          guess: guess,
          guessReason: GuessReason.none,
          guessWord: null,
          likely: const ['food'],
          snoozed: false,
        ),
        source: source,
        category: category,
        notified: false,
        snoozed: false,
      );
    }

    PaymentAlertMsg alertOf(TodayPayment p) => buildAlertBatch(
      l10n,
      [p],
      {p.entry.id},
      masked: false,
      now: alertsNow,
    ).alerts.single;

    test('a guess reads "Looks like" and names the category', () {
      final a = alertOf(payment(guess: 'food'));
      expect(a.body, 'Looks like Food');
      expect(a.subText, 'Food');
      expect(a.badgeLetter, 'S');
      expect(a.title, endsWith(' to swiggy'));
    });

    test('the amount and payee ride along for the popup header', () {
      final p = payment(guess: 'food');
      final a = alertOf(p);
      expect(a.amountPaise, p.entry.amount.value);
      expect(a.payee, p.entry.payeeLabelText(l10n));
    });

    test('hidden amounts send no header text for the popup', () {
      final a = buildAlertBatch(
        l10n,
        [payment(guess: 'food')],
        {1},
        masked: true,
        now: alertsNow,
      ).alerts.single;
      expect((a.amountPaise, a.payee), (0, ''));
    });

    test('a guess offers Yes with its category', () {
      final a = alertOf(payment(guess: 'food'));
      expect(a.acceptLabel, 'Yes, Food');
      expect(a.acceptCategory, 'food');
    });

    test('a sorted payment offers Yes with its own category', () {
      final a = alertOf(
        payment(source: CategorySource.userTxn, category: 'shopping'),
      );
      expect(a.acceptLabel, 'Yes, ${categoryLabel(l10n, 'shopping')}');
      expect(a.acceptCategory, 'shopping');
    });

    test('no guess and not sorted says so, with no sub text', () {
      final a = alertOf(payment());
      expect(a.acceptLabel, isNull);
      expect(a.acceptCategory, isNull);
      expect(a.body, 'Not sorted yet');
      expect(a.subText, '');
      expect(a.badgeArgb, FincyColors.light.accent.toARGB32());
    });

    test('no payee falls back to the rupee sign on the badge', () {
      final a = alertOf(payment(payee: null));
      expect(a.badgeLetter, '₹');
    });

    test('the badge letter is one upper-cased character', () {
      // Whatever the platform's upper-casing of 'ß' gives, one letter is kept.
      expect(alertOf(payment(payee: 'ßeta')).badgeLetter, hasLength(1));
      expect(alertOf(payment(payee: 'amazon')).badgeLetter, 'A');
    });

    test('a custom category colours the badge in the light palette', () {
      CustomCategories.replace(const [
        CustomCategory(
          id: 'custom:1',
          name: 'Pets',
          icon: 'pets',
          colorIndex: 2,
        ),
      ]);
      addTearDown(CustomCategories.clear);
      final a = alertOf(
        payment(source: CategorySource.userTxn, category: 'custom:1'),
      );
      expect(a.badgeArgb, CategoryPalette.light[2].toARGB32());
      expect(a.body, 'Sorted as Pets');
    });
  });
}
