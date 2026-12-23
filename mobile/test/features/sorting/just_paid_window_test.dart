import 'dart:async';

import 'package:fincy/app/clock.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/sorting/sorting_providers.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/questions.dart';
import '../../support/shell_harness.dart';

Future<void> _wait([int ms = 200]) =>
    Future<void>.delayed(Duration(milliseconds: ms));

// Two fixtures, as the same fixture twice is one payment (a duplicate).
IncomingSms _shop(DateTime at, String shop) =>
    shop.startsWith('SEPT') || shop.startsWith('NOV')
    ? fixtureSms('sbi_upi_debit', receivedAt: at, rename: {'CHAI POINT': shop})
    : fixtureSms('hdfc_upi_sent', receivedAt: at, rename: {'SWIGGY': shop});

bool _same(Iterable<String> a, List<String> b) =>
    a.length == b.length && a.toSet().containsAll(b);

void main() {
  group('justPaidPeriod', () {
    test('is this IST month and the one before it', () {
      // 10 Dec 2026 11:30 IST: 1 Nov 2026 IST to 1 Jan 2027 IST.
      expect(justPaidPeriod(DateTime.utc(2026, 12, 10, 6)), (
        fromUtc: DateTime.utc(2026, 10, 31, 18, 30),
        toUtc: DateTime.utc(2026, 12, 31, 18, 30),
      ));
    });

    test('moves on at the next IST month', () {
      // 15 Jan 2027: 1 Dec 2026 IST to 1 Feb 2027 IST.
      expect(justPaidPeriod(DateTime.utc(2027, 1, 15, 6)), (
        fromUtc: DateTime.utc(2026, 11, 30, 18, 30),
        toUtc: DateTime.utc(2027, 1, 31, 18, 30),
      ));
    });

    test('an IST month change shows before UTC changes month', () {
      // 18:30 UTC on 30 Nov 2026 is already 1 Dec in IST.
      expect(
        justPaidPeriod(DateTime.utc(2026, 11, 30, 18, 30)).fromUtc,
        DateTime.utc(2026, 10, 31, 18, 30),
      );
      expect(
        justPaidPeriod(DateTime.utc(2026, 11, 30, 18, 30)).toUtc,
        DateTime.utc(2026, 12, 31, 18, 30),
      );
    });

    test('the last second of an IST month is still that month', () {
      // 18:29:59 UTC on 30 Nov 2026 is 23:59:59 IST, still November.
      expect(justPaidPeriod(DateTime.utc(2026, 11, 30, 18, 29, 59)), (
        fromUtc: DateTime.utc(2026, 9, 30, 18, 30),
        toUtc: DateTime.utc(2026, 11, 30, 18, 30),
      ));
    });
  });

  group('uncategorised count', () {
    final period = justPaidPeriod(DateTime.utc(2026, 12, 10, 6));

    ProviderContainer make(Stream<List<CategoryQuestion>> Function() stream) {
      final c = ProviderContainer(
        overrides: [periodQuestionsProvider.overrideWith((ref, p) => stream())],
      );
      addTearDown(c.dispose);
      c.listen(uncategorisedCountProvider(period), (_, _) {});
      return c;
    }

    test('is the number of payments, not the cards', () async {
      // One payee with 3 payments and another with 2: 5 payments on 2 cards.
      final c = make(
        () => Stream.value([question(count: 3), question(count: 2)]),
      );
      await _wait();
      expect(c.read(uncategorisedCountProvider(period)).value, 5);
    });

    test('is 0 for no questions', () async {
      final c = make(() => Stream.value(const []));
      await _wait();
      expect(c.read(uncategorisedCountProvider(period)).value, 0);
    });

    test('passes loading through', () {
      final c = make(() => StreamController<List<CategoryQuestion>>().stream);
      expect(c.read(uncategorisedCountProvider(period)).isLoading, isTrue);
    });

    test('passes an error through', () async {
      final c = make(() => Stream.error(StateError('x')));
      await _wait();
      expect(c.read(uncategorisedCountProvider(period)).hasError, isTrue);
    });
  });

  test('a failed read is not retried', () async {
    final c = ProviderContainer(
      overrides: [
        engineProvider.overrideWith((ref) => throw StateError('x')),
        settledProvider.overrideWith((ref) => Stream.value(true)),
        firstReadProvider.overrideWithValue(false),
      ],
    );
    addTearDown(c.dispose);
    c.listen(categoryQuestionsProvider, (_, _) {});
    await _wait();
    expect(c.read(categoryQuestionsProvider).hasError, isTrue);
  });

  group('with a real engine', () {
    late FincyEngine engine;
    late ProviderContainer container;
    late DateTime clock;
    var clockReads = 0;

    Future<void> open(
      List<IncomingSms> messages,
      DateTime now, {
      bool firstRead = false,
      Stream<bool>? settledStream,
    }) async {
      clock = now;
      clockReads = 0;
      engine = await openMemoryEngine();
      await engine.ingest(messages);
      container = ProviderContainer(
        overrides: [
          engineProvider.overrideWithValue(engine),
          settledProvider.overrideWith(
            (ref) => settledStream ?? Stream.value(true),
          ),
          firstReadProvider.overrideWithValue(firstRead),
          clockSourceProvider.overrideWithValue(() {
            clockReads++;
            return clock;
          }),
        ],
      );
      container
        ..listen(settledProvider, (_, _) {})
        ..listen(categoryQuestionsProvider, (_, _) {});
    }

    Iterable<String> keys() =>
        container.read(categoryQuestionsProvider).value!.map((q) => q.key);

    tearDown(() async {
      container.dispose();
      await engine.close();
    });

    test('Just paid has no card for a payment before the window', () async {
      await open([
        _shop(DateTime.utc(2026, 10, 31, 10), 'OCT SHOP'),
        _shop(DateTime.utc(2026, 11, 5, 10), 'NOV SHOP'),
      ], DateTime.utc(2026, 12, 10, 6));
      await _wait();
      expect(keys(), ['nov shop']);
    });

    // Polls until the Just paid keys are [want], up to a few seconds.
    Future<void> untilKeys(List<String> want) async {
      for (var i = 0; i < 100 && !_same(keys(), want); i++) {
        await _wait(50);
      }
      expect(keys(), want);
    }

    test('the window moves at the next IST midnight', () async {
      // 0.1 s before 1 Nov 2026 IST: the window is Sept and Oct.
      await open([
        _shop(DateTime.utc(2026, 9, 10, 10), 'SEPT SHOP'),
        _shop(DateTime.utc(2026, 10, 10, 10), 'OCT SHOP'),
      ], DateTime.utc(2026, 10, 31, 18, 29, 59, 900));
      await _wait();
      expect(keys(), unorderedEquals(['sept shop', 'oct shop']));

      // The month turns: September leaves with no new write.
      clock = DateTime.utc(2026, 10, 31, 18, 30, 1);
      await untilKeys(['oct shop']);
    });

    test('the timer is armed again after a settled rebuild', () async {
      final settled = StreamController<bool>();
      addTearDown(settled.close);
      await open(
        [
          _shop(DateTime.utc(2026, 9, 10, 10), 'SEPT SHOP'),
          _shop(DateTime.utc(2026, 10, 10, 10), 'OCT SHOP'),
        ],
        DateTime.utc(2026, 10, 31, 12),
        settledStream: settled.stream,
      );
      settled.add(true);
      await _wait();
      expect(keys(), unorderedEquals(['sept shop', 'oct shop']));

      // A read ends: the provider rebuilds, now 0.5 s from midnight.
      settled.add(false);
      await _wait();
      clock = DateTime.utc(2026, 10, 31, 18, 29, 59, 500);
      settled.add(true);
      await _wait(100);
      clock = DateTime.utc(2026, 10, 31, 18, 30, 1);
      await untilKeys(['oct shop']);
    });

    test('a timer that comes due after dispose does nothing', () async {
      await open([
        _shop(DateTime.utc(2026, 9, 10, 10), 'SEPT SHOP'),
      ], DateTime.utc(2026, 10, 31, 18, 29, 59, 900));
      await _wait(50);
      final reads = clockReads;
      container.dispose();
      // The timer would have fired at 100 ms and rebuilt the provider, which
      // reads the clock again.
      await _wait(400);
      expect(clockReads, reads);
    });

    group('periodQuestionsProvider', () {
      final sepToOct = (
        fromUtc: DateTime.utc(2026, 8, 31, 18, 30),
        toUtc: DateTime.utc(2026, 10, 31, 18, 30),
      );

      test('asks only about payments inside the period', () async {
        await open([
          _shop(DateTime.utc(2026, 8, 10, 10), 'AUG SHOP'),
          _shop(DateTime.utc(2026, 9, 10, 10), 'SEPT SHOP'),
        ], DateTime.utc(2026, 12, 10, 6));
        container.listen(periodQuestionsProvider(sepToOct), (_, _) {});
        await _wait();
        expect(
          container
              .read(periodQuestionsProvider(sepToOct))
              .value!
              .map((q) => q.key),
          ['sept shop'],
        );
        expect(container.read(uncategorisedCountProvider(sepToOct)).value, 1);
      });

      test("leaves out today's payments by the injected clock", () async {
        // 10 Dec 2026 11:30 IST; the payment came 5 minutes before.
        await open([
          _shop(DateTime.utc(2026, 12, 10, 5, 55), 'TODAY SHOP'),
        ], DateTime.utc(2026, 12, 10, 6));
        final all = (
          fromUtc: DateTime.utc(2026, 9, 30, 18, 30),
          toUtc: DateTime.utc(2026, 12, 31, 18, 30),
        );
        container.listen(periodQuestionsProvider(all), (_, _) {});
        await _wait();
        expect(container.read(periodQuestionsProvider(all)).value, isEmpty);
      });

      test('moves at the next IST midnight', () async {
        await open([
          _shop(DateTime.utc(2026, 12, 10, 5, 55), 'TODAY SHOP'),
        ], DateTime.utc(2026, 12, 10, 18, 29, 59, 900));
        final all = (
          fromUtc: DateTime.utc(2026, 9, 30, 18, 30),
          toUtc: DateTime.utc(2026, 12, 31, 18, 30),
        );
        container.listen(periodQuestionsProvider(all), (_, _) {});
        await _wait(50);
        expect(container.read(periodQuestionsProvider(all)).value, isEmpty);
        // Midnight turns: the payment is no longer today's.
        clock = DateTime.utc(2026, 12, 10, 18, 30, 1);
        for (var i = 0; i < 100; i++) {
          if (container.read(periodQuestionsProvider(all)).value!.isNotEmpty) {
            break;
          }
          await _wait(50);
        }
        expect(
          container.read(periodQuestionsProvider(all)).value!.map((q) => q.key),
          ['today shop'],
        );
      });

      test('is empty during the first read', () async {
        await open(
          [_shop(DateTime.utc(2026, 9, 10, 10), 'SEPT SHOP')],
          DateTime.utc(2026, 12, 10, 6),
          firstRead: true,
        );
        container.listen(periodQuestionsProvider(sepToOct), (_, _) {});
        await _wait();
        expect(
          container.read(periodQuestionsProvider(sepToOct)).value,
          isEmpty,
        );
      });

      test('reads again when a read ends', () async {
        final settled = StreamController<bool>();
        addTearDown(settled.close);
        await open(
          [_shop(DateTime.utc(2026, 9, 10, 10), 'SEPT SHOP')],
          DateTime.utc(2026, 12, 10, 6),
          settledStream: settled.stream,
        );
        container.listen(periodQuestionsProvider(sepToOct), (_, _) {});
        settled.add(false);
        await _wait();
        expect(
          container.read(periodQuestionsProvider(sepToOct)).hasValue,
          isFalse,
        );
        settled.add(true);
        await _wait();
        expect(
          container.read(periodQuestionsProvider(sepToOct)).value,
          hasLength(1),
        );
      });
    });
  });
}
