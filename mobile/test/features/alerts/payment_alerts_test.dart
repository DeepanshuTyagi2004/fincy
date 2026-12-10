import 'dart:convert';

import 'package:fincy/app/mask_amounts.dart';
import 'package:fincy/features/alerts/alerts_providers.dart';
import 'package:fincy/features/alerts/payment_alerts.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import 'alerts_harness.dart';

Future<void> _on(AlertsRig rig) async {
  await rig.container.read(paymentAlertsEnabledProvider.notifier).set(true);
  rig.host.alertCalls.clear();
}

void main() {
  group('sync', () {
    test('posts only never-notified payments', () async {
      final rig = await openRig(todaySms([5, 6]));
      await _on(rig);
      final plan = await rig.engine.alertPlan(now: () => alertsNow);
      final old = plan.show.last.entry.id;
      // Posted before, then swiped away: it stays on Home but is not re-posted.
      await rig.engine.markNotified([old]);

      await rig.container.read(paymentAlertsProvider).sync();

      final batch = rig.host.postedBatches.single;
      expect(batch.alerts.map((a) => a.txnId), [plan.show.first.entry.id]);
      expect(batch.summaryLines, hasLength(2));
      final after = await rig.engine.alertPlan(now: () => alertsNow);
      expect(after.newIds, isEmpty);

      // Nothing new: the summary is rebuilt, no payment is posted again.
      await rig.container.read(paymentAlertsProvider).sync();
      expect(rig.host.postedBatches.last.alerts, isEmpty);
    });

    test('masks amounts when the user hides them', () async {
      final rig = await openRig(todaySms([5]));
      await _on(rig);
      await rig.container.read(maskAmountsProvider.notifier).set(true);
      await rig.container.read(paymentAlertsProvider).sync();
      expect(
        rig.host.postedBatches.single.alerts.single.title,
        startsWith('₹ ••••'),
      );
    });

    test(
      "clears handled and yesterday's, and the summary with the last",
      () async {
        final rig = await openRig([
          ...todaySms([5]),
          ...todaySms([6]).map(
            (m) => IncomingSms(
              sender: m.sender,
              body: m.body,
              receivedAt: DateTime.utc(2026, 12, 9, 6),
            ),
          ),
        ]);
        await _on(rig);
        await rig.container.read(paymentAlertsProvider).sync();
        expect(rig.host.alertCalls, ['post']);
        final shown = (await rig.engine.alertPlan(now: () => alertsNow)).show;
        expect(shown, hasLength(1));
        rig.host.alertCalls.clear();

        // The user handles the one payment of today.
        await rig.engine.markHandled(shown.single.entry.id, HandledHow.yes);
        await rig.container.read(paymentAlertsProvider).sync();
        expect(rig.host.alertCalls, [
          'cancel:${shown.single.entry.id}',
          'cancelAll',
        ]);
        expect(rig.host.postedBatches, hasLength(1));

        // Cleared once: the next sync is quiet.
        rig.host.alertCalls.clear();
        await rig.container.read(paymentAlertsProvider).sync();
        expect(rig.host.alertCalls, isEmpty);
      },
    );

    test('a clear with payments left cancels only those', () async {
      final rig = await openRig(todaySms([5, 6]));
      await _on(rig);
      await rig.container.read(paymentAlertsProvider).sync();
      final shown = (await rig.engine.alertPlan(now: () => alertsNow)).show;
      rig.host.alertCalls.clear();
      await rig.engine.markHandled(shown.first.entry.id, HandledHow.sorted);
      await rig.container.read(paymentAlertsProvider).sync();
      expect(rig.host.alertCalls, ['cancel:${shown.first.entry.id}', 'post']);
      expect(rig.host.postedBatches.last.summaryLines, hasLength(1));
    });

    test('does nothing when disabled', () async {
      final rig = await openRig(todaySms([5]));
      await rig.container
          .read(paymentAlertsEnabledProvider.notifier)
          .set(false);
      rig.host.alertCalls.clear();
      await rig.container.read(paymentAlertsProvider).sync();
      expect(rig.host.alertCalls, isEmpty);
      expect(
        (await rig.engine.alertPlan(now: () => alertsNow)).newIds,
        hasLength(1),
      );
    });

    test('does nothing without OS permission', () async {
      final rig = await openRig(todaySms([5]));
      await _on(rig);
      rig.notifications.granted = false;
      await rig.container.read(paymentAlertsProvider).sync();
      expect(rig.host.alertCalls, isEmpty);
      expect(
        (await rig.engine.alertPlan(now: () => alertsNow)).newIds,
        hasLength(1),
      );
    });
  });

  group('payment alerts flag', () {
    test('turning off cancels all and tells native', () async {
      final rig = await openRig(const []);
      final notifier = rig.container.read(
        paymentAlertsEnabledProvider.notifier,
      );
      await notifier.set(true);
      expect(rig.host.alertCalls, ['enabled:true']);
      await notifier.set(false);
      expect(rig.host.alertCalls, [
        'enabled:true',
        'enabled:false',
        'cancelAll',
      ]);
      expect(rig.container.read(paymentAlertsEnabledProvider), false);
      expect(utf8.decode(rig.keys.values['payment_alerts']!), 'off');
    });

    test('default follows permission', () async {
      for (final granted in [true, false]) {
        final rig = await openRig(const []);
        rig.notifications.granted = granted;
        rig.container.listen(paymentAlertsEnabledProvider, (_, _) {});
        await pumpEventQueue();
        expect(rig.container.read(paymentAlertsEnabledProvider), granted);
      }
    });

    test('a stored choice wins over the permission', () async {
      final rig = await openRig(const []);
      rig.keys.values['payment_alerts'] = utf8.encode('off');
      rig.container.listen(paymentAlertsEnabledProvider, (_, _) {});
      await pumpEventQueue();
      expect(rig.container.read(paymentAlertsEnabledProvider), false);
      final other = await openRig(const []);
      other.keys.values['payment_alerts'] = utf8.encode('on');
      other.notifications.granted = false;
      other.container.listen(paymentAlertsEnabledProvider, (_, _) {});
      await pumpEventQueue();
      expect(other.container.read(paymentAlertsEnabledProvider), true);
    });

    test('a choice made while loading is kept', () async {
      final rig = await openRig(const []);
      rig.container.listen(paymentAlertsEnabledProvider, (_, _) {});
      await rig.container
          .read(paymentAlertsEnabledProvider.notifier)
          .set(false);
      await pumpEventQueue();
      expect(rig.container.read(paymentAlertsEnabledProvider), false);
    });

    test('an unreadable store counts as off', () async {
      final rig = await openRig(const []);
      rig.keys.values['payment_alerts'] = [0xff];
      rig.container.listen(paymentAlertsEnabledProvider, (_, _) {});
      await pumpEventQueue();
      expect(rig.container.read(paymentAlertsEnabledProvider), false);
    });
  });
}
