import 'dart:convert';
import 'dart:math';

import 'package:fincy/app/categories.dart';
import 'package:fincy/app/dealt.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/theme/pigments.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_key_store.dart';

void main() {
  test(
    'never the colour or flow dealt last, and kept over a restart',
    () async {
      final keys = MemoryKeyStore();
      final deck = await DealDeck.load(keys, random: Random(1));
      var last = deck.of('payment:0');
      for (var i = 1; i < 100; i++) {
        final next = deck.of('payment:$i');
        expect(next.pigment, isNot(last.pigment));
        expect(next.flow, isNot(last.flow));
        last = next;
      }
      expect(deck.of('payment:5'), deck.peek('payment:5'));
      await deck.saved;
      final again = await DealDeck.load(keys);
      expect(again.peek('payment:99'), last);
      // Only hashes are stored.
      expect(
        utf8.decode((await keys.read(dealtKey))!),
        isNot(contains('payment')),
      );
    },
  );

  test('holds a bounded number and keeps groups', () async {
    final keys = MemoryKeyStore();
    final deck = await DealDeck.load(keys, random: Random(1));
    final group = deck.of('group:a', keep: true);
    for (var i = 0; i < DealDeck.limit + 5; i++) {
      deck.of('payment:$i');
    }
    await deck.saved;
    final stored = jsonDecode(utf8.decode((await keys.read(dealtKey))!));
    expect(stored, hasLength(DealDeck.limit));
    expect(deck.peek('group:a'), group);
    expect(deck.peek('payment:0'), isNull);
  });

  test('providers: derived until read, a broken store deals afresh', () async {
    final keys = MemoryKeyStore();
    await keys.write(dealtKey, utf8.encode('not json'));
    final container = ProviderContainer(
      overrides: [keyStoreProvider.overrideWithValue(keys)],
    );
    addTearDown(container.dispose);
    expect(container.read(dealtProvider('payment:1')), isA<Dealt>());
    final deck = await container.read(dealDeckProvider.future);
    expect(container.read(dealtProvider('payment:1')), deck.peek('payment:1'));
    expect(
      container.read(groupDealtProvider('group:x')),
      Dealt.derived('group:x'),
    );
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
