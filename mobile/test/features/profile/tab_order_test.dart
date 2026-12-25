import 'dart:async';
import 'dart:convert';

import 'package:fincy/app/providers.dart';
import 'package:fincy/app/tab_order.dart';
import 'package:fincy/features/splits/splits_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/memory_key_store.dart';
import '../../support/profile_harness.dart' show containerOf;
import '../../support/shell_harness.dart';

Finder _tab(int i) => find.byKey(ValueKey('nav-tab-$i'));

/// The tab branches in the order the bar shows them, left to right.
List<int> _barOrder(WidgetTester tester) {
  double x(int i) => tester.getCenter(_tab(i)).dx;
  final tabs = [0, 1, 2, 3]..sort((a, b) => x(a).compareTo(x(b)));
  return tabs;
}

MemoryKeyStore _stored(String value) =>
    MemoryKeyStore()..values['tab_order'] = utf8.encode(value);

/// Holds every save back until [gate] is completed.
class _SlowKeyStore extends MemoryKeyStore {
  final gate = Completer<void>();

  @override
  Future<void> write(String name, List<int> value) async {
    if (name == 'tab_order') await gate.future;
    await super.write(name, value);
  }
}

class _FullKeyStore extends MemoryKeyStore {
  @override
  Future<void> write(String name, List<int> value) async {
    if (name == 'tab_order') throw Exception('full');
    await super.write(name, value);
  }
}

void main() {
  shellTest('default order matches today', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(tester, engine);
    expect(containerOf(tester).read(tabOrderProvider), [0, 1, 2, 3]);
    expect(_barOrder(tester), [0, 1, 2, 3]);
  });

  shellTest('the arrows move a tab and the order persists', (tester) async {
    final engine = await openEngine(tester);
    final keys = MemoryKeyStore();
    await pumpApp(
      tester,
      engine,
      keys: keys,
      initialLocation: '/settings/tab-order',
    );
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byTooltip('Move Splits up'));
      await tester.pumpAndSettle();
    }
    expect(containerOf(tester).read(tabOrderProvider), [3, 0, 1, 2]);
    expect(utf8.decode(keys.values['tab_order']!), '3,0,1,2');
    expect(find.text('Fincy opens on'), findsOneWidget);
    // The line under the first tab is that tab's own.
    expect(find.text('Who owes whom'), findsOneWidget);
    await tester.tap(find.byTooltip('Move Splits down'));
    await tester.pumpAndSettle();
    expect(containerOf(tester).read(tabOrderProvider), [0, 3, 1, 2]);
  });

  shellTest('a second move before the first is saved keeps both', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    final keys = _SlowKeyStore();
    await pumpApp(
      tester,
      engine,
      keys: keys,
      initialLocation: '/settings/tab-order',
    );
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip('Move Splits up'));
      await tester.pumpAndSettle();
    }
    keys.gate.complete();
    await tester.pumpAndSettle();
    expect(containerOf(tester).read(tabOrderProvider), [0, 3, 1, 2]);
    expect(utf8.decode(keys.values['tab_order']!), '0,3,1,2');
  });

  shellTest('a move that cannot be saved is put back', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      keys: _FullKeyStore(),
      initialLocation: '/settings/tab-order',
    );
    await tester.tap(find.byTooltip('Move Splits up'));
    await tester.pumpAndSettle();
    expect(containerOf(tester).read(tabOrderProvider), [0, 1, 2, 3]);
    expect(find.text('That did not work. Try again.'), findsOneWidget);
  });

  shellTest('the ends cannot move further', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(tester, engine, initialLocation: '/settings/tab-order');
    for (final label in ['Move Home up', 'Move Splits down']) {
      await tester.tap(find.byTooltip(label));
      await tester.pumpAndSettle();
    }
    expect(containerOf(tester).read(tabOrderProvider), [0, 1, 2, 3]);
  });

  shellTest('nav bar renders a saved order', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(tester, engine, keys: _stored('3,0,1,2'));
    expect(_barOrder(tester), [3, 0, 1, 2]);
  });

  shellTest('tap on moved tab opens its branch', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(tester, engine, keys: _stored('3,0,1,2'));
    await tester.tap(_tab(3));
    await tester.pumpAndSettle();
    expect(find.byType(SplitsPage), findsOneWidget);
  });

  test('invalid stored value falls back to default', () async {
    for (final bad in ['0,0,1,2', '0,1,2', '0,1,2,4', 'a,b,c,d', '']) {
      final container = ProviderContainer(
        overrides: [keyStoreProvider.overrideWithValue(_stored(bad))],
      );
      addTearDown(container.dispose);
      await container.read(tabOrderProvider.notifier).loaded;
      expect(container.read(tabOrderProvider), [0, 1, 2, 3], reason: bad);
    }
  });

  shellTest('reset restores default', (tester) async {
    final engine = await openEngine(tester);
    final keys = _stored('3,2,1,0');
    await pumpApp(
      tester,
      engine,
      keys: keys,
      initialLocation: '/settings/tab-order',
    );
    expect(containerOf(tester).read(tabOrderProvider), [3, 2, 1, 0]);
    await tester.tap(find.text('Reset to default'));
    await tester.pumpAndSettle();
    expect(containerOf(tester).read(tabOrderProvider), [0, 1, 2, 3]);
    expect(utf8.decode(keys.values['tab_order']!), '0,1,2,3');
  });

  test('app opens on first tab in order', () async {
    final container = ProviderContainer(
      overrides: [keyStoreProvider.overrideWithValue(_stored('3,0,1,2'))],
    );
    addTearDown(container.dispose);
    expect(await firstTabPath(container), '/splits');
    final fresh = ProviderContainer(
      overrides: [keyStoreProvider.overrideWithValue(MemoryKeyStore())],
    );
    addTearDown(fresh.dispose);
    expect(await firstTabPath(fresh), '/home');
  });
}
