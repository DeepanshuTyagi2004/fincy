import 'package:fincy/app/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// A UTC instant at [hour]:[minute] IST on 9 Dec 2026.
DateTime ist(int hour, [int minute = 0]) => DateTime.utc(
  2026,
  12,
  9,
  hour,
  minute,
).subtract(const Duration(hours: 5, minutes: 30));

void main() {
  group('greetingFor', () {
    test('morning is 05:00 to 11:59 IST', () {
      expect(greetingFor(ist(5)), Greeting.morning);
      expect(greetingFor(ist(11, 59)), Greeting.morning);
    });

    test('afternoon is 12:00 to 16:59 IST', () {
      expect(greetingFor(ist(12)), Greeting.afternoon);
      expect(greetingFor(ist(16, 59)), Greeting.afternoon);
    });

    test('evening is 17:00 to 04:59 IST', () {
      expect(greetingFor(ist(17)), Greeting.evening);
      expect(greetingFor(ist(23, 59)), Greeting.evening);
      expect(greetingFor(ist(0)), Greeting.evening);
      expect(greetingFor(ist(4, 59)), Greeting.evening);
    });
  });

  group('autoThemeModeFor', () {
    test('light from 06:00 to 17:59 IST', () {
      expect(autoThemeModeFor(ist(6)), ThemeMode.light);
      expect(autoThemeModeFor(ist(17, 59)), ThemeMode.light);
    });

    test('dark from 18:00 to 05:59 IST', () {
      expect(autoThemeModeFor(ist(18)), ThemeMode.dark);
      expect(autoThemeModeFor(ist(5, 59)), ThemeMode.dark);
      expect(autoThemeModeFor(ist(0)), ThemeMode.dark);
    });
  });

  group('clockProvider', () {
    testWidgets('emits now at once and again every minute, then stops', (
      tester,
    ) async {
      var now = DateTime.utc(2026, 12, 9, 6);
      final seen = <DateTime>[];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [clockSourceProvider.overrideWithValue(() => now)],
          child: Consumer(
            builder: (context, ref, _) {
              ref.listen(clockProvider, (_, next) {
                final v = next.value;
                if (v != null) seen.add(v);
              });
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pump();
      expect(seen, [DateTime.utc(2026, 12, 9, 6)]);

      now = DateTime.utc(2026, 12, 9, 6, 1);
      await tester.pump(clockTick);
      expect(seen.last, now);
      expect(seen, hasLength(2));

      // Unmounted: the timer is cancelled and nothing more arrives.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(clockTick);
      expect(seen, hasLength(2));
    });

    test('the default source is the real clock', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final read = container.read(clockSourceProvider)();
      expect(read.isUtc, isTrue);
      expect(
        read.difference(DateTime.now().toUtc()).abs(),
        lessThan(const Duration(seconds: 5)),
      );
    });
  });
}
