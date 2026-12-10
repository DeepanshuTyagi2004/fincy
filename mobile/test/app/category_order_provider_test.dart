import 'dart:async';

import 'package:fincy/app/categories.dart';
import 'package:fincy/app/category_order.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shell_harness.dart';

Future<void> _pump() => Future<void>.delayed(const Duration(milliseconds: 200));

void main() {
  late FincyEngine engine;
  late StreamController<bool> settled;

  setUp(() async {
    engine = await openMemoryEngine();
    settled = StreamController<bool>();
  });
  tearDown(() async {
    await settled.close();
    await engine.close();
  });

  ProviderContainer make({bool firstRead = false}) {
    final c = ProviderContainer(
      overrides: [
        engineProvider.overrideWithValue(engine),
        settledProvider.overrideWith((ref) => settled.stream),
        firstReadProvider.overrideWithValue(firstRead),
      ],
    );
    addTearDown(c.dispose);
    // The stream needs a listener or closing it in tearDown never ends.
    c.listen(settledProvider, (_, _) {});
    return c;
  }

  test('the first read has no ranking: the order is the default one', () async {
    final c = make(firstRead: true)..listen(categoryOrderProvider, (_, _) {});
    await _pump();
    expect(c.read(categoryRankProvider).value, isEmpty);
    expect(c.read(categoryOrderProvider), allCategories());
  });

  test('a settled ledger ranks every category, a new one included', () async {
    final c = make()..listen(categoryOrderProvider, (_, _) {});
    settled.add(true);
    await _pump();
    expect(c.read(categoryRankProvider).value, kCategories);

    final made = await engine.createCategory(
      name: 'Pets',
      icon: 'pets',
      colorIndex: 0,
    );
    await _pump();
    expect(c.read(categoryRankProvider).value, contains(made.id));
  });

  test('a ranking emitted during a read waits for the settle', () async {
    final c = make()..listen(categoryRankProvider, (_, _) {});
    settled.add(false);
    await _pump();
    expect(c.read(categoryRankProvider).hasValue, isFalse);

    settled.add(true);
    await _pump();
    expect(c.read(categoryRankProvider).value, kCategories);
  });
}
