import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/shell_harness.dart';

/// Just paid's category sheet: search first, chips, and the guess on top.

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await _settle(tester);
}

Finder _key(String k) => find.byKey(ValueKey(k));

Future<FincyEngine> _openSheet(WidgetTester tester) async {
  final engine = await openEngine(
    tester,
    messages: [
      fixtureSms(
        'hdfc_upi_sent',
        receivedAt: DateTime.utc(2026, 12, 6),
        rename: const {'SWIGGY': 'RAJU STORE'},
      ),
    ],
  );
  await pumpApp(
    tester,
    engine,
    size: const Size(390, 2400),
    reducedMotion: true,
    initialLocation: '/just-paid',
  );
  await _settle(tester);
  await _tap(
    tester,
    find.byWidgetPredicate((w) => w.key.toString().contains("'change-")),
  );
  return engine;
}

Future<LedgerEntry> _payment(WidgetTester tester, FincyEngine engine) async =>
    (await tester.runAsync(() => engine.watchLedger().first))!.single;

Future<void> _name(WidgetTester tester, String words) async {
  await tester.enterText(find.byType(TextField).last, words);
  await tester.pump();
}

void main() {
  shellTest('Yes on the card takes the guess', (tester) async {
    final engine = await _openSheet(tester);
    await _tap(tester, _key('cat-guess'));
    expect((await _payment(tester, engine)).category, 'groceries');
  });

  shellTest('a chip without subcategories picks at once', (tester) async {
    final engine = await _openSheet(tester);
    await _tap(tester, _key('cat-other'));
    final paid = await _payment(tester, engine);
    expect(paid.category, 'other');
    expect(paid.categorySource, isNot(CategorySource.none));
  });

  shellTest('a subcategory added from the chips is picked', (tester) async {
    final engine = await _openSheet(tester);
    await _tap(tester, _key('cat-transport'));
    await _tap(tester, _key('sub-add-transport'));
    await _name(tester, 'Ferry');
    await _tap(tester, find.text('Save'));
    final paid = await _payment(tester, engine);
    expect(paid.category, 'transport');
    expect(paid.subcategory, isNotNull);
  });

  for (final (how, key) in [
    ('New category below', 'cat-new'),
    ('a search with no match', 'cat-create'),
  ]) {
    shellTest('$how makes a category and picks it', (tester) async {
      final engine = await _openSheet(tester);
      if (key == 'cat-create') await _name(tester, 'Ferry');
      await _tap(tester, _key(key));
      await tester.enterText(_key('category-name'), 'Ferry');
      await tester.pump();
      await _tap(tester, find.text('Save category'));
      expect(isCustomCategory((await _payment(tester, engine)).category), true);
    });
  }

  shellTest('a search marks the guess among the tiles', (tester) async {
    final engine = await openEngine(
      tester,
      messages: [
        fixtureSms(
          'hdfc_upi_sent',
          receivedAt: DateTime.utc(2026, 12, 6),
          rename: const {'SWIGGY': 'RAJU STORE'},
        ),
      ],
    );
    await pumpApp(
      tester,
      engine,
      size: const Size(390, 2400),
      reducedMotion: true,
    );
    await _settle(tester);
    await _tap(tester, _key('ask-change'));
    await _name(tester, 'grocer');
    expect(find.text("Fincy's guess"), findsOneWidget);
  });
}
