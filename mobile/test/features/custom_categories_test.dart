import 'dart:async';

import 'package:fincy/app/categories.dart';
import 'package:fincy/app/theme/category_tokens.dart';
import 'package:fincy/features/categories/category_editor.dart';
import 'package:fincy/l10n/gen/app_localizations_en.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';
import '../support/profile_harness.dart';
import '../support/shell_harness.dart';
import '../support/list_search_checks.dart';

Future<CustomCategory> _make(
  WidgetTester tester,
  FincyEngine engine, [
  String name = 'Hobby',
]) async {
  final made = (await tester.runAsync(
    () => engine.createCategory(name: name, icon: 'pets', colorIndex: 1),
  ))!;
  CustomCategories.put(made);
  return made;
}

Future<void> _openSettings(
  WidgetTester tester,
  FincyEngine engine, {
  Size size = const Size(390, 844),
  double textScale = 1,
  bool dark = true,
}) => ProfileRig(FakeApi()).pump(
  tester,
  engine,
  location: '/settings/categories',
  size: size,
  textScale: textScale,
  dark: dark,
);

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const ValueKey('category-name')), text);
  await tester.pump();
}

void main() {
  setUp(CustomCategories.clear);
  tearDown(CustomCategories.clear);

  group('Settings > Categories', () {
    shellTest('empty, then makes a category with an icon and colour', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await _openSettings(tester, engine);
      expect(find.textContaining('None yet'), findsOneWidget);
      expect(find.text('Built in'), findsOneWidget);

      await tapText(tester, 'New category');
      expect(find.text('Name'), findsOneWidget);
      await _type(tester, '  Hobby  ');
      await tester.tap(find.byKey(const ValueKey('cat-icon-gym')));
      await tester.tap(find.byKey(const ValueKey('cat-colour-3')));
      await tester.pump();
      await tapText(tester, 'Save category');

      expect(find.textContaining('None yet'), findsNothing);
      await settleReal(tester);
      expect(find.text('Hobby', skipOffstage: false), findsOneWidget);
      final stored = (await tester.runAsync(engine.customCategories))!.single;
      expect(stored.name, 'Hobby');
      expect(stored.icon, 'gym');
      expect(stored.colorIndex, 3);
      expect(categoryLabel(AppLocalizationsEn(), stored.id), 'Hobby');
      expect(categoryIcon(stored.id), Icons.fitness_center_outlined);
    });

    shellTest('refuses an empty, built-in or duplicate name', (tester) async {
      final engine = await openEngine(tester);
      await _make(tester, engine);
      await _openSettings(tester, engine);

      await tapText(tester, 'New category');
      await tapText(tester, 'Save category');
      expect(find.text('Give it a name.'), findsOneWidget);

      await _type(tester, 'hOBby');
      expect(find.text('Give it a name.'), findsNothing);
      await tapText(tester, 'Save category');
      expect(
        find.text('You already have a category with that name.'),
        findsOneWidget,
      );

      await _type(tester, 'FOOD');
      await tapText(tester, 'Save category');
      expect(
        find.text('You already have a category with that name.'),
        findsOneWidget,
      );
      expect((await tester.runAsync(engine.customCategories))!, hasLength(1));
    });

    shellTest('stops typing at 24 characters', (tester) async {
      final engine = await openEngine(tester);
      await _openSettings(tester, engine);
      await tapText(tester, 'New category');
      await _type(tester, 'x' * 30);
      expect(find.text('24 of 24'), findsOneWidget);
    });

    shellTest('renames and restyles; payments keep the category', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      final made = await _make(tester, engine);
      await _openSettings(tester, engine);
      await tester.tap(find.byTooltip('Edit Hobby'));
      await settleReal(tester);
      expect(find.text('Edit category'), findsOneWidget);
      await _type(tester, 'Hobby and vets');
      await tester.tap(find.byKey(const ValueKey('cat-colour-5')));
      await tester.pump();
      await tapText(tester, 'Save category');
      expect(find.text('Hobby and vets'), findsOneWidget);
      final stored = (await tester.runAsync(engine.customCategories))!.single;
      expect(stored.id, made.id);
      expect(stored.colorIndex, 5);
    });

    shellTest('a category named like a later built-in one can be restyled', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await _make(tester, engine, 'pets');
      await _openSettings(tester, engine);
      await tester.tap(find.byTooltip('Edit pets'));
      await settleReal(tester);
      await tester.tap(find.byKey(const ValueKey('cat-colour-5')));
      await tester.pump();
      await tapText(tester, 'Save category');
      final stored = (await tester.runAsync(engine.customCategories))!.single;
      expect(stored.name, 'pets');
      expect(stored.colorIndex, 5);
    });

    shellTest('saving a category that is gone says so', (tester) async {
      final engine = await openEngine(tester);
      await _openSettings(tester, engine);
      const ghost = CustomCategory(
        id: 'custom:gone',
        name: 'Gone',
        icon: 'pets',
        colorIndex: 0,
      );
      final context = tester.element(find.byType(Scaffold).first);
      unawaited(showCategoryEditor(context, existing: ghost));
      await settleReal(tester);
      await tester.ensureVisible(find.text('Save category'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save category'));
      await settleReal(tester);
      expect(find.text('That did not work. Try again.'), findsOneWidget);
    });

    shellTest('a save that fails says so and keeps the sheet', (tester) async {
      final engine = await openEngine(tester);
      await _openSettings(tester, engine);
      await tapText(tester, 'New category');
      await _type(tester, 'Hobby');
      await tester.runAsync(engine.close);
      await tester.ensureVisible(find.text('Save category'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save category'));
      await settleReal(tester);
      expect(find.text('That did not work. Try again.'), findsOneWidget);
      expect(find.text('Save category'), findsOneWidget);
    });

    shellTest('tapping a row edits it too', (tester) async {
      final engine = await openEngine(tester);
      await _make(tester, engine);
      await _openSettings(tester, engine);
      await tester.tap(find.text('Hobby'));
      await settleReal(tester);
      expect(find.text('Edit category'), findsOneWidget);
    });

    shellTest('deleting moves its payments to Other by default', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      final made = await _make(tester, engine);
      await tester.runAsync(() => engine.setCategory(3, made.id));
      await tester.runAsync(
        () => engine.setBudget(category: made.id, monthlyPaise: 100000),
      );
      await _openSettings(tester, engine);
      await tester.tap(find.byTooltip('Delete Hobby'));
      await settleReal(tester);
      expect(find.text('Delete Hobby?'), findsOneWidget);
      expect(find.byKey(ValueKey('move-${made.id}')), findsNothing);
      await tapText(tester, 'Delete category');
      // The sheet only picks where the payments go; a dialog deletes.
      expect(find.text('The Hobby category'), findsOneWidget);
      await tapText(tester, 'Delete category');

      expect(find.byKey(ValueKey('mine-${made.id}')), findsNothing);
      expect(find.textContaining('None yet'), findsOneWidget);
      expect(await tester.runAsync(engine.customCategories), isEmpty);
      final entry = (await tester.runAsync(
        () => engine.watchLedger().first,
      ))!.firstWhere((e) => e.id == 3);
      expect(entry.category, 'other');
      expect((await tester.runAsync(engine.budgets))!.single.category, 'other');
    });

    shellTest('deleting can move its payments to another category', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      final made = await _make(tester, engine);
      await tester.runAsync(() => engine.setCategory(3, made.id));
      await _openSettings(tester, engine);
      await tester.tap(find.byTooltip('Delete Hobby'));
      await settleReal(tester);
      await tester.tap(find.byKey(const ValueKey('move-groceries')));
      await tester.pump();
      await tapText(tester, 'Delete category');
      await tapText(tester, 'Delete category');
      final entry = (await tester.runAsync(
        () => engine.watchLedger().first,
      ))!.firstWhere((e) => e.id == 3);
      expect(entry.category, 'groceries');
    });

    shellTest('dismissing the delete sheet keeps the category', (tester) async {
      final engine = await openEngine(tester);
      await _make(tester, engine);
      await _openSettings(tester, engine);
      await tester.tap(find.byTooltip('Delete Hobby'));
      await settleReal(tester);
      await tester.tapAt(const Offset(10, 10));
      await settleReal(tester);
      expect(find.text('Hobby'), findsOneWidget);
      expect(await tester.runAsync(engine.customCategories), hasLength(1));
    });

    shellTest('a failed delete says so and keeps the category', (tester) async {
      final engine = await openEngine(tester);
      await _make(tester, engine);
      await _openSettings(tester, engine);
      await tester.tap(find.byTooltip('Delete Hobby'));
      await settleReal(tester);
      await tester.runAsync(
        () => engine.database.customStatement('DROP TABLE category_rules'),
      );
      await tapText(tester, 'Delete category');
      await tapText(tester, 'Delete category');
      expect(find.text('That did not work. Try again.'), findsOneWidget);
      expect(find.text('Hobby'), findsOneWidget);
    });

    shellTest('fits 320 dp at 200% text in the light theme', (tester) async {
      final engine = await openEngine(tester);
      await _make(tester, engine, 'A very long category nam');
      await _openSettings(
        tester,
        engine,
        size: const Size(320, 568),
        textScale: 2,
        dark: false,
      );
      expect(tester.takeException(), isNull);
      expect(find.textContaining('A very long'), findsOneWidget);
      await tapText(tester, 'New category');
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.byKey(const ValueKey('cat-colour-7')));
      await tester.ensureVisible(find.text('Save category'));
      expect(tester.takeException(), isNull);
      await _type(tester, 'a very long category nam');
      // The button sits at the foot of a scrolling sheet; layout is what this
      // test checks, so press it directly.
      tester
          .widget<FincyButton>(
            find.widgetWithText(FincyButton, 'Save category'),
          )
          .onPressed!();
      await settleReal(tester);
      expect(tester.takeException(), isNull);
      expect(
        find.text(
          'You already have a category with that name.',
          skipOffstage: false,
        ),
        findsOneWidget,
      );
    });

    for (final width in [320.0, 360.0, 384.0, 430.0]) {
      shellTest('choice grids fill the sheet width at ${width.toInt()} dp', (
        tester,
      ) async {
        final engine = await openEngine(tester);
        await _openSettings(
          tester,
          engine,
          size: Size(width, 844),
          textScale: 2,
        );
        await tapText(tester, 'New category');
        expect(tester.takeException(), isNull);
        final field = tester.getRect(
          find.byKey(const ValueKey('category-name')),
        );
        const gap = 8.0;
        Rect rect(String key) =>
            tester.getRect(find.byKey(ValueKey(key), skipOffstage: false));
        final iconRow = [
          for (var i = 0; i < kCategoryIcons.length; i++)
            rect('cat-icon-${kCategoryIcons.keys.elementAt(i)}'),
        ];
        final colours = [
          for (var i = 0; i < CategoryPalette.length; i++)
            rect('cat-colour-$i'),
        ];
        final firstIcons = iconRow.where((r) => r.top == iconRow.first.top);
        final firstColours = colours.where((r) => r.top == colours.first.top);
        expect(firstIcons.length, firstColours.length);
        for (final row in [firstIcons, firstColours]) {
          expect(row.first.left, closeTo(field.left, 0.5));
          expect(field.right - row.last.right, lessThanOrEqualTo(gap));
        }
        for (var i = 0; i < firstColours.length; i++) {
          expect(
            firstColours.elementAt(i).left,
            closeTo(firstIcons.elementAt(i).left, 0.5),
          );
        }
        for (final r in [...iconRow, ...colours]) {
          expect(r.width, greaterThanOrEqualTo(48));
          expect(r.height, greaterThanOrEqualTo(48));
        }
      });
    }

    shellTest('delete sheet fits 320 dp at 200% text in the light theme', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await _make(tester, engine, 'A very long category nam');
      await _openSettings(
        tester,
        engine,
        size: const Size(320, 568),
        textScale: 2,
        dark: false,
      );
      await tester.tap(find.byTooltip('Delete A very long category nam'));
      await settleReal(tester);
      expect(tester.takeException(), isNull);
      await see(tester, find.text('Delete category'));
      expect(tester.takeException(), isNull);
    });
  });

  group('search', () {
    shellTest('one field over own and built-in categories', (tester) async {
      final engine = await openEngine(tester);
      final made = await _make(tester, engine);
      await _openSettings(tester, engine, size: const Size(390, 2400));
      await expectSearches(
        tester,
        'groc',
        kept: find.byKey(const ValueKey('builtin-groceries')),
        gone: find.byKey(ValueKey('mine-${made.id}')),
      );
      await searchList(tester, 'hobby');
      expect(find.byKey(ValueKey('mine-${made.id}')), findsOneWidget);
      expect(find.byKey(const ValueKey('builtin-groceries')), findsNothing);
    });

    shellTest('where a deleted category\'s payments go', (tester) async {
      final engine = await openEngine(tester);
      await _make(tester, engine);
      await _openSettings(tester, engine, size: const Size(390, 2400));
      await tester.tap(find.byTooltip('Delete Hobby'));
      await settleReal(tester);
      final sheet = find.byType(BottomSheet);
      final field = find.descendant(
        of: sheet,
        matching: find.byKey(const ValueKey('list-search')),
      );
      await tester.enterText(field, 'groc');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('move-groceries')), findsOneWidget);
      expect(find.byKey(const ValueKey('move-food')), findsNothing);
      await tester.enterText(field, 'zzz');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('list-search-none')), findsOneWidget);
    });
  });
}
