import 'dart:async';

import 'package:fincy/app/clock.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/sorting/sorting_providers.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/shell_harness.dart';

Future<void> _pump() => Future<void>.delayed(const Duration(milliseconds: 200));

void main() {
  late FincyEngine engine;
  late StreamController<bool> settled;
  late ProviderContainer container;
  late List<List<CategoryQuestion>> seen;
  late int rebuilds;

  setUp(() async {
    engine = await openMemoryEngine();
    settled = StreamController<bool>();
    container = ProviderContainer(
      overrides: [
        engineProvider.overrideWithValue(engine),
        // The fixtures are dated early Dec 2026: pin the Just paid window.
        clockSourceProvider.overrideWithValue(
          () => DateTime.utc(2026, 12, 10, 6),
        ),
        settledProvider.overrideWith((ref) => settled.stream),
        firstReadProvider.overrideWithValue(false),
      ],
    );
    seen = [];
    rebuilds = 0;
  });
  tearDown(() async {
    container.dispose();
    await settled.close();
    await engine.close();
  });

  void listen() {
    container
      ..listen(settledProvider, (_, _) {})
      ..listen(ledgerProvider, (_, _) {})
      ..listen(categoryQuestionsProvider, (_, next) {
        // A rebuild shows as loading with the old value kept.
        if (next.isLoading && next.hasValue) rebuilds++;
        final value = next.value;
        if (value != null) seen.add(value);
      });
  }

  test('one write while settled does not rebuild the questions', () async {
    await engine.ingest(unbrandedMessages.take(1).toList());
    listen();
    settled.add(true);
    await _pump();
    seen.clear();
    rebuilds = 0;

    await engine.ingest(unbrandedMessages.skip(1).take(1).toList());
    await _pump();

    expect(seen.last, hasLength(2));
    expect(rebuilds, 0);
  });

  test('a value emitted during a read is not shown until it settles', () async {
    await engine.ingest(unbrandedMessages.take(1).toList());
    listen();
    settled.add(true);
    await _pump();
    expect(container.read(categoryQuestionsProvider).value, hasLength(1));

    settled.add(false);
    await _pump();
    await engine.ingest(unbrandedMessages.skip(1).take(1).toList());
    await _pump();
    expect(container.read(categoryQuestionsProvider).value, hasLength(1));

    settled.add(true);
    await _pump();
    expect(container.read(categoryQuestionsProvider).value, hasLength(2));
  });

  test(
    'a provider first built during a read shows its value at settle',
    () async {
      await engine.ingest(unbrandedMessages.take(2).toList());
      settled.add(false);
      listen();
      await _pump();
      expect(container.read(categoryQuestionsProvider).hasValue, isFalse);

      settled.add(true);
      await _pump();
      expect(container.read(categoryQuestionsProvider).value, hasLength(2));
    },
  );
}
