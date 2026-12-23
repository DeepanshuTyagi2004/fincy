import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/catch_up.dart';
import 'package:fincy/app/clock.dart';
import 'package:fincy/app/import_controller.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/alerts/alert_accepts.dart';
import 'package:fincy/features/onboarding/notification_permission.dart';
import 'package:fincy/features/today/answer_today.dart';
import 'package:fincy/platform/contract.g.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_host_api.dart';
import '../../support/flow_harness.dart';
import '../../support/memory_key_store.dart';
import '../../support/shell_harness.dart';
import 'alerts_harness.dart';

final _apply = Provider<Future<bool> Function()>(
  (ref) =>
      () => applyAlertAccepts(ref),
);

Future<List<TodayPayment>> _today(AlertsRig rig) async =>
    (await rig.engine.alertPlan(now: () => alertsNow)).show;

/// The payment Fincy only guesses (the second shop of [todaySms]).
Future<TodayPayment> _guessed(AlertsRig rig) async => (await _today(
  rig,
)).firstWhere((p) => !p.sorted && p.question.guess != null);

void main() {
  group('applyAlertAccepts', () {
    test('nothing queued writes nothing', () async {
      final rig = await openRig(todaySms([5]));
      expect(await rig.container.read(_apply)(), false);
      expect(await _today(rig), hasLength(1));
    });

    test('a sorted payment is confirmed: handled, category kept', () async {
      final rig = await openRig([
        fixtureSms('hdfc_upi_sent', receivedAt: DateTime.utc(2026, 12, 10, 5)),
      ]);
      final p = (await _today(rig)).single;
      expect(p.sorted, true);
      rig.host.accepts.add(
        AlertAcceptMsg(txnId: p.entry.id, category: p.entry.pick),
      );
      expect(await rig.container.read(_apply)(), true);
      expect(await _today(rig), isEmpty);
      expect(await rig.engine.rules(), isEmpty);
    });

    test('a Yes from before subcategories confirms and keeps the '
        'subcategory', () async {
      final rig = await openRig(todaySms([5, 6]));
      final guessed = await _guessed(rig);
      await rig.engine.upsertRule(
        guessed.question.rulePattern!,
        'transport/metro',
      );
      final p = (await _today(
        rig,
      )).firstWhere((t) => t.entry.id == guessed.entry.id);
      expect((p.sorted, p.entry.pick), (true, 'transport/metro'));

      rig.host.accepts.add(
        AlertAcceptMsg(txnId: p.entry.id, category: 'transport'),
      );
      expect(await rig.container.read(_apply)(), true);
      expect(
        (await _today(rig)).map((t) => t.entry.id),
        isNot(contains(p.entry.id)),
      );
      final rules = await rig.engine.rules();
      expect(rules.map((r) => r.pick), ['transport/metro']);
    });

    test('a guess with a payee writes a rule and handles it', () async {
      final rig = await openRig(todaySms([5, 6]));
      final p = await _guessed(rig);
      final guess = p.question.guess!;
      final pattern = p.question.rulePattern!;
      rig.host.accepts.add(AlertAcceptMsg(txnId: p.entry.id, category: guess));
      expect(await rig.container.read(_apply)(), true);
      expect(await _today(rig), hasLength(1));
      final rules = await rig.engine.rules();
      expect(rules.map((r) => (r.pattern, r.category)), [(pattern, guess)]);
    });

    test('a stale tap (handled in the app meanwhile) writes nothing', () async {
      final rig = await openRig(todaySms([5, 6]));
      final p = await _guessed(rig);
      await rig.engine.markHandled(p.entry.id, HandledHow.yes);
      rig.host.accepts.add(
        AlertAcceptMsg(txnId: p.entry.id, category: p.question.guess!),
      );
      expect(await rig.container.read(_apply)(), false);
      expect(await rig.engine.rules(), isEmpty);
    });

    test('a missing id or a changed suggestion writes nothing', () async {
      final rig = await openRig(todaySms([5, 6]));
      final p = await _guessed(rig);
      rig.host.accepts
        ..add(AlertAcceptMsg(txnId: 99999, category: 'food'))
        ..add(AlertAcceptMsg(txnId: p.entry.id, category: 'no-such-category'));
      expect(await rig.container.read(_apply)(), false);
      expect(await _today(rig), hasLength(2));
      expect(await rig.engine.rules(), isEmpty);
    });

    test(
      'an applied tap is acknowledged, a second pass writes nothing',
      () async {
        final rig = await openRig(todaySms([5, 6]));
        final p = await _guessed(rig);
        rig.host.accepts.add(
          AlertAcceptMsg(txnId: p.entry.id, category: p.question.guess!),
        );
        expect(await rig.container.read(_apply)(), true);
        expect(rig.host.accepts, isEmpty);
        expect(await rig.container.read(_apply)(), false);
      },
    );

    test('stale and unknown taps are acknowledged, not kept', () async {
      final rig = await openRig(todaySms([5, 6]));
      final p = await _guessed(rig);
      rig.host.accepts
        ..add(AlertAcceptMsg(txnId: 99999, category: 'food'))
        ..add(AlertAcceptMsg(txnId: p.entry.id, category: 'no-such-category'));
      await rig.container.read(_apply)();
      expect(rig.host.accepts, isEmpty);
    });

    test('a failing tap stays queued and does not block the others', () async {
      final rig = await openRig(todaySms([5, 6]));
      final p = await _guessed(rig);
      rig.host.ackFailsFor = 99999;
      rig.host.accepts
        ..add(AlertAcceptMsg(txnId: 99999, category: 'food'))
        ..add(AlertAcceptMsg(txnId: p.entry.id, category: p.question.guess!));
      expect(await rig.container.read(_apply)(), true);
      expect(rig.host.accepts.map((a) => a.txnId), [99999]);
      expect(await rig.engine.rules(), hasLength(1));
    });
  });

  group('writeTodayAnswer', () {
    TodayPayment handBuilt(LedgerEntry e, {String? pattern}) => TodayPayment(
      question: CategoryQuestion(
        key: 'txn:${e.id}',
        rulePattern: pattern,
        txnIds: [e.id],
        shown: e,
        count: 1,
        totalPaise: e.amount.value,
        guess: 'food',
        guessReason: GuessReason.none,
        guessWord: null,
        likely: const ['food'],
        snoozed: false,
      ),
      source: CategorySource.none,
      category: 'other',
      notified: false,
      snoozed: false,
    );

    test('without a payee pattern only this payment is categorised', () async {
      final rig = await openRig(todaySms([5]));
      final real = (await _today(rig)).single.entry;
      final how = await writeTodayAnswer(
        rig.engine,
        handBuilt(real),
        'food',
        always: true,
      );
      expect(how, TodayWrite.once);
      expect(await rig.engine.rules(), isEmpty);
      expect(await _today(rig), isEmpty);
    });

    test('a pattern without always still only categorises this one', () async {
      final rig = await openRig(todaySms([5]));
      final real = (await _today(rig)).single.entry;
      final how = await writeTodayAnswer(
        rig.engine,
        handBuilt(real, pattern: 'raju kirana'),
        'food',
        always: false,
      );
      expect(how, TodayWrite.once);
      expect(await rig.engine.rules(), isEmpty);
    });
  });

  group('catch-up', () {
    final now = DateTime.utc(2026, 12, 10, 6);

    Future<(FakeHostApi, ProviderContainer, FincyEngine)> open() async {
      final engine = await openMemoryEngine();
      addTearDown(engine.close);
      await engine.ingest(todaySms([5, 6]));
      final host = FakeHostApi();
      final c = ProviderContainer(
        overrides: [
          initialAuthStateProvider.overrideWithValue(const Ready()),
          engineProvider.overrideWithValue(engine),
          hostApiProvider.overrideWithValue(host),
          platformProvider.overrideWithValue(TargetPlatform.android),
          keyStoreProvider.overrideWithValue(MemoryKeyStore()),
          notificationPermissionProvider.overrideWithValue(FakeNotifications()),
          clockSourceProvider.overrideWithValue(() => now),
          emptyReadRetriesProvider.overrideWithValue(const [Duration.zero]),
        ],
      );
      addTearDown(c.dispose);
      return (host, c, engine);
    }

    test('the Yes taps are applied first, under the lease', () async {
      final (host, c, engine) = await open();
      final p = (await engine.alertPlan(
        now: () => now,
      )).show.firstWhere((p) => !p.sorted && p.question.guess != null);
      host.accepts.add(
        AlertAcceptMsg(txnId: p.entry.id, category: p.question.guess!),
      );
      expect(await c.read(catchUpProvider).background(), isTrue);
      expect(host.acceptTakes, 1);
      expect((await engine.rules()), hasLength(1));
      // The alert sync that follows sees the payment as handled.
      final posted = host.postedBatches.single;
      expect(posted.alerts.map((a) => a.txnId), isNot(contains(p.entry.id)));
    });

    test(
      'a host that cannot hand over the taps never fails the read',
      () async {
        final (host, c, _) = await open();
        host.acceptsFail = true;
        expect(await c.read(catchUpProvider).background(), isTrue);
        expect(host.alertCalls, contains('release'));
      },
    );
  });
}
