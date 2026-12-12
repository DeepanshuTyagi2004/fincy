import 'dart:convert';

import 'package:fincy/app/providers.dart';
import 'package:fincy/app/tab_order.dart';
import 'package:fincy/features/splits/splits_page.dart';
import 'package:fincy/widgets/fincy_card.dart';
import 'package:flutter/gestures.dart' show kLongPressTimeout;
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

void main() {
  shellTest('default order matches today', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(tester, engine);
    expect(containerOf(tester).read(tabOrderProvider), [0, 1, 2, 3]);
    expect(_barOrder(tester), [0, 1, 2, 3]);
  });

  shellTest('reorder persists and nav bar shows new order', (tester) async {
    final engine = await openEngine(tester);
    final keys = MemoryKeyStore();
    await pumpApp(
      tester,
      engine,
      keys: keys,
      initialLocation: '/settings/tab-order',
    );
    // Drag Splits (the last row) to the top.
    await tester.drag(
      find.byIcon(Icons.drag_handle_rounded).last,
      const Offset(0, -400),
    );
    await tester.pumpAndSettle();
    expect(containerOf(tester).read(tabOrderProvider), [3, 0, 1, 2]);
    expect(utf8.decode(keys.values['tab_order']!), '3,0,1,2');
  });

  shellTest('holding anywhere on a row starts the drag', (tester) async {
    final engine = await openEngine(tester);
    final keys = MemoryKeyStore();
    await pumpApp(
      tester,
      engine,
      keys: keys,
      initialLocation: '/settings/tab-order',
    );
    // Long-press the Splits title (not the handle), then drag to the top.
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Splits')),
    );
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await gesture.moveBy(const Offset(0, -400));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(containerOf(tester).read(tabOrderProvider), [3, 0, 1, 2]);
    // The handle has a spoken label, not a tooltip that eats the hold.
    expect(
      find.descendant(
        of: find.byType(ReorderableListView),
        matching: find.byType(Tooltip),
      ),
      findsNothing,
    );
  });

  shellTest('the rows sit in one grouped card', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(tester, engine, initialLocation: '/settings/tab-order');
    expect(
      find.ancestor(of: find.text('Home'), matching: find.byType(FincyCard)),
      findsOneWidget,
    );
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
