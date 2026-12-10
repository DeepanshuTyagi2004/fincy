import 'package:fincy/app/categories.dart';
import 'package:fincy/features/alerts/alert_text.dart';
import 'package:fincy/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';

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
    expect(a.title, contains(' · '));
    expect(a.body, matches(r'^Not sorted yet · \d{1,2}:\d{2} [ap]m$'));
    expect(a.splitLabel, 'Split');
    expect(a.changeLabel, 'Change category');
    expect(batch.summaryLines, hasLength(2));
    expect(batch.summaryLines.first, a.title);
    expect(batch.summaryTitle, startsWith('2 payments today · ₹'));
    expect(batch.publicText, 'New payment');
    expect(batch.channelName, 'Payment alerts');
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
    expect(
      batch.alerts.single.body,
      startsWith('${categoryLabel(l10n, p.category)} · '),
    );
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
    expect(batch.alerts.first.title, startsWith('₹ •••• · '));
    expect(batch.summaryTitle, '2 payments today · ₹ ••••');
    expect(batch.summaryLines.every((l) => l.startsWith('₹ ••••')), true);
    expect(batch.alerts, hasLength(2));
  });
}
