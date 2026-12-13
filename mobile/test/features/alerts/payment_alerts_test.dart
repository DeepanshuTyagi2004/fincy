import 'dart:convert';

import 'package:fincy/app/clock.dart';
import 'package:fincy/app/import_controller.dart' show hostApiProvider;
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/onboarding/notification_permission.dart';
import 'package:fincy/app/categories.dart' show CustomCategories;
import 'package:fincy/app/mask_amounts.dart';
import 'package:fincy/features/alerts/alerts_providers.dart';
import 'package:fincy/features/alerts/payment_alerts.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/platform/contract.g.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_host_api.dart';
import 'alerts_harness.dart';

class _FailingHost extends FakeHostApi {
  _FailingHost({this.post = false});

  final bool post;
  bool cancel = false;

  @override
  Future<void> postPaymentAlerts(AlertBatchMsg batch) async {
    if (post) throw StateError('post');
    await super.postPaymentAlerts(batch);
  }

  @override
  Future<void> cancelPaymentAlerts(List<int> txnIds) async {
    if (cancel) throw StateError('cancel');
    await super.cancelPaymentAlerts(txnIds);
  }
}

Future<void> _on(AlertsRig rig) async {
  await rig.container.read(paymentAlertsEnabledProvider.notifier).set(true);
  rig.host.alertCalls.clear();
}

IncomingSms _canara(String verb, int rupees, int balance, DateTime at) =>
    IncomingSms(
      sender: 'VM-CANBNK',
      body: RawText(
        'An amount of INR $rupees.00 has been $verb to your account '
        'XXX1234 on ${at.day}/12/2026. Total Avail.bal INR $balance.00. '
        'Dial 1930 to report cyber fraud- Canara Bank',
      ),
      receivedAt: at,
    );

/// A missed credit of 480 rupees on account 1234 (a later debit of 500 leaves
/// 9,980 where 9,500 was expected).
List<IncomingSms> get _missedCredit => [
  _canara('CREDITED', 10000, 10000, DateTime.utc(2026, 12, 5, 9)),
  _canara('DEBITED', 500, 9980, DateTime.utc(2026, 12, 6, 3)),
];

/// A missed debit of 480 rupees (the balance is 480 lower than expected).
List<IncomingSms> get _missedDebit => [
  _canara('CREDITED', 10000, 10000, DateTime.utc(2026, 12, 5, 9)),
  _canara('DEBITED', 500, 9020, DateTime.utc(2026, 12, 6, 3)),
];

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
      final rig = await openRig(todaySms([5, 6]));
      await _on(rig);
      await rig.container.read(maskAmountsProvider.notifier).set(true);
      await rig.container.read(paymentAlertsProvider).sync();
      final batch = rig.host.postedBatches.single;
      expect(
        batch.alerts.map((a) => a.title),
        everyElement(startsWith('₹ ••••')),
      );
      expect(batch.summaryTitle, '2 payments today · ₹ ••••');
      expect(batch.summaryTitle, isNot(matches(RegExp(r'₹\s*\d'))));
      expect(batch.summaryLines, hasLength(2));
      expect(batch.summaryLines, everyElement(startsWith('₹ ••••')));
      expect(batch.summaryLines.join(), isNot(matches(RegExp(r'\d'))));
    });

    test(
      'a fresh container reads the stored mask before its first sync',
      () async {
        final rig = await openRig(todaySms([5, 6]));
        await _on(rig);
        await rig.keys.write('mask_amounts', utf8.encode('on'));
        await rig.container.read(paymentAlertsProvider).sync();
        final batch = rig.host.postedBatches.single;
        expect(
          batch.alerts.map((a) => a.title),
          everyElement(startsWith('₹ ••••')),
        );
        expect(batch.summaryLines.join(), isNot(matches(RegExp(r'\d'))));
      },
    );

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

  group('failures', () {
    test('a failed post does not mark notified', () async {
      final rig = await openRig(todaySms([5]), host: _FailingHost(post: true));
      await _on(rig);
      await expectLater(
        rig.container.read(paymentAlertsProvider).sync(),
        throwsA(isA<StateError>()),
      );
      expect(
        (await rig.engine.alertPlan(now: () => alertsNow)).newIds,
        hasLength(1),
      );
    });

    test('a failed cancel does not mark cleared', () async {
      final host = _FailingHost();
      final rig = await openRig(todaySms([5]), host: host);
      await _on(rig);
      await rig.container.read(paymentAlertsProvider).sync();
      final id = (await rig.engine.alertPlan(
        now: () => alertsNow,
      )).show.single.entry.id;
      await rig.engine.markHandled(id, HandledHow.yes);
      host.cancel = true;
      await expectLater(
        rig.container.read(paymentAlertsProvider).sync(),
        throwsA(isA<StateError>()),
      );
      expect((await rig.engine.alertPlan(now: () => alertsNow)).clear, [id]);
    });

    test('the first sync of a fresh container reads the stored flag', () async {
      final rig = await openRig(todaySms([5]));
      rig.keys.values['payment_alerts'] = utf8.encode('on');
      await rig.container.read(paymentAlertsProvider).sync();
      expect(rig.host.alertCalls, ['post']);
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

  group('balance gap alert', () {
    test('a new gap posts one balance-check alert', () async {
      final rig = await openRig(_missedCredit);
      await _on(rig);
      await rig.container.read(paymentAlertsProvider).sync();
      final msg = rig.host.balanceGapAlerts.single;
      expect(msg.title, 'Fincy noticed ₹480 more in Canara ••1234');
      expect(msg.body, 'Tap to check');
      expect(msg.publicTitle, 'Fincy · Balance check');
      expect(msg.route, Routes.balanceChecks);
      expect(msg.channelName, 'Payment alerts');
    });

    test('a gap of money that left says less', () async {
      final rig = await openRig(_missedDebit);
      await _on(rig);
      await rig.container.read(paymentAlertsProvider).sync();
      expect(
        rig.host.balanceGapAlerts.single.title,
        'Fincy noticed ₹480 less in Canara ••1234',
      );
    });

    test('each gap alerts once', () async {
      final rig = await openRig(_missedCredit);
      await _on(rig);
      await rig.container.read(paymentAlertsProvider).sync();
      await rig.container.read(paymentAlertsProvider).sync();
      expect(rig.host.balanceGapAlerts, hasLength(1));
    });

    test('no alert while payment alerts are off', () async {
      final rig = await openRig(_missedCredit);
      await rig.container
          .read(paymentAlertsEnabledProvider.notifier)
          .set(false);
      await rig.container.read(paymentAlertsProvider).sync();
      expect(rig.host.balanceGapAlerts, isEmpty);
      // The gap was not used up: it alerts once the switch is on.
      await _on(rig);
      await rig.container.read(paymentAlertsProvider).sync();
      expect(rig.host.balanceGapAlerts, hasLength(1));
    });

    test('switching alerts off cancels the balance-check alert', () async {
      final rig = await openRig(_missedCredit);
      await _on(rig);
      await rig.container
          .read(paymentAlertsEnabledProvider.notifier)
          .set(false);
      expect(rig.host.balanceGapCancels, 1);
    });

    test('the end-of-day clear leaves the balance-check alert', () async {
      final rig = await openRig(todaySms([5]));
      await _on(rig);
      await rig.container.read(paymentAlertsProvider).sync();
      final late = DateTime.utc(2026, 12, 11, 6);
      rig.container.updateOverrides([
        engineProvider.overrideWithValue(rig.engine),
        keyStoreProvider.overrideWithValue(rig.keys),
        hostApiProvider.overrideWithValue(rig.host),
        notificationPermissionProvider.overrideWithValue(rig.notifications),
        clockSourceProvider.overrideWithValue(() => late),
      ]);
      await rig.container.read(paymentAlertsProvider).sync();
      expect(rig.host.alertCalls, contains('cancelAll'));
      expect(rig.host.balanceGapCancels, 0);
    });

    test('an unsettled ledger holds the gap back, uncounted', () async {
      final rig = await openRig(const []);
      await _on(rig);
      rig.engine.beginExternalRun();
      await rig.engine.ingest(_missedCredit);
      await rig.container.read(paymentAlertsProvider).sync();
      expect(rig.host.balanceGapAlerts, isEmpty);
      await rig.engine.endExternalRun();
      await rig.container.read(paymentAlertsProvider).sync();
      expect(rig.host.balanceGapAlerts, hasLength(1));
    });

    test('hide amounts drops the amount', () async {
      final rig = await openRig(_missedCredit);
      await _on(rig);
      await rig.container.read(maskAmountsProvider.notifier).set(true);
      await rig.container.read(paymentAlertsProvider).sync();
      final msg = rig.host.balanceGapAlerts.single;
      expect(msg.title, "Fincy noticed money in Canara ••1234 it didn't see");
      expect(msg.title, isNot(matches(RegExp(r'₹|480'))));
      expect(msg.publicTitle, isNot(matches(RegExp(r'₹|\d'))));
    });
  });

  test(
    'a custom category is named in the text without any screen open',
    () async {
      final rig = await openRig(todaySms([5, 6]));
      await _on(rig);
      final plan = await rig.engine.alertPlan(now: () => alertsNow);
      final p = plan.show.firstWhere((p) => !p.sorted);
      final pets = await rig.engine.createCategory(
        name: 'Pets',
        icon: 'pets',
        colorIndex: 2,
      );
      await rig.engine.upsertRule(p.question.rulePattern!, pets.id);
      // Nothing watches customCategoriesProvider here, as in the headless engine.
      CustomCategories.clear();
      addTearDown(CustomCategories.clear);
      await rig.container.read(paymentAlertsProvider).sync();
      final a = rig.host.postedBatches.single.alerts.firstWhere(
        (a) => a.txnId == p.entry.id,
      );
      expect(a.body, 'Sorted as Pets');
      expect(a.acceptLabel, 'Yes, Pets');
    },
  );
}
