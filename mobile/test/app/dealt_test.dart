import 'dart:convert';
import 'dart:math';

import 'package:fincy/app/categories.dart';
import 'package:fincy/app/dealt.dart';
import 'package:fincy/app/payee_tile.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/theme/pigments.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_key_store.dart';

void main() {
  test('a draw avoids the shown colour, and the used while it can', () async {
    final deck = await DealDeck.load(MemoryKeyStore(), random: Random(1));
    var last = deck.draw();
    final seen = {last};
    for (var i = 0; i < 200; i++) {
      final next = deck.draw(avoid: last);
      expect(next.pigment, isNot(last.pigment));
      seen.add(last = next);
    }
    expect(seen, hasLength(12));
    for (var i = 0; i < 50; i++) {
      expect(deck.draw(used: seen.skip(1)), seen.first);
      // All used: any colour but the one shown.
      expect(deck.draw(avoid: seen.first, used: seen), isNot(seen.first));
    }
  });

  test('a group keeps its colour over a restart, by hash only', () async {
    final keys = MemoryKeyStore();
    final deck = await DealDeck.load(keys, random: Random(1));
    final dealt = deck.draw();
    deck.keepAs('group:a', dealt);
    await deck.saved;
    expect((await DealDeck.load(keys)).peek('group:a'), dealt);
    expect(utf8.decode((await keys.read(dealtKey))!), isNot(contains('group')));
  });

  test('payments dealt by an earlier version are dropped', () async {
    final keys = MemoryKeyStore();
    await keys.write(
      dealtKey,
      utf8.encode(
        jsonEncode([
          [stableHash('payment:1'), 2, 3, 0],
          [stableHash('group:1'), 2, 3, 1],
        ]),
      ),
    );
    final deck = await DealDeck.load(keys);
    expect(deck.peek('payment:1'), isNull);
    expect(deck.peek('group:1')!.pigment, Pigments.of('utilities'));
  });

  test('a broken store deals afresh', () async {
    final keys = MemoryKeyStore();
    await keys.write(dealtKey, utf8.encode('not json'));
    final container = ProviderContainer(
      overrides: [keyStoreProvider.overrideWithValue(keys)],
    );
    addTearDown(container.dispose);
    final deck = await container.read(dealDeckProvider.future);
    expect(deck.peek('group:1'), isNull);
    final dealt = deck.draw();
    deck.keepAs('group:1', dealt);
    expect(deck.peek('group:1'), dealt);
  });

  test('every category has a pigment; own and unknown ones are stable', () {
    for (final key in [...kCategories, ...kIncomeCategories]) {
      expect(Pigments.builtIn, contains(key));
    }
    expect({for (final k in kCategories) Pigments.of(k)}, hasLength(29));
    expect(Pigments.of('custom:gone'), Pigments.of('custom:gone'));
    expect(Pigments.custom, hasLength(Pigments.customSlots));
  });
}
