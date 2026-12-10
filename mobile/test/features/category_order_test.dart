import 'package:fincy/app/categories.dart';
import 'package:fincy/app/category_order.dart';
import 'package:fincy/features/sorting/compact_category_back.dart';
import 'package:fincy/features/sorting/full_category_back.dart';
import 'package:fincy/features/transaction/category_sheet.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/entries.dart';
import '../support/pump_fincy.dart';
import '../support/questions.dart';

const _gym = CustomCategory(
  id: 'custom:gym',
  name: 'Gym',
  icon: 'gym',
  colorIndex: 0,
);
const _pets = CustomCategory(
  id: 'custom:pets',
  name: 'Pets',
  icon: 'pets',
  colorIndex: 1,
);

Future<void> _open(
  WidgetTester tester, {
  List<String> rank = const [],
  List<CategoryChoice?>? answers,
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  await pumpFincy(
    tester,
    Builder(
      builder: (context) => TextButton(
        onPressed: () async {
          final choice = await showCategorySheet(context, entry());
          answers?.add(choice);
        },
        child: const Text('open'),
      ),
    ),
    rank: rank,
    size: size,
    textScale: textScale,
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const ValueKey('cat-search')), text);
  await tester.pumpAndSettle();
}

double _top(WidgetTester tester, String key) =>
    tester.getTopLeft(find.byKey(ValueKey(key))).dy;

void main() {
  setUp(CustomCategories.clear);
  tearDown(CustomCategories.clear);

  group('ordering helpers', () {
    test('orderCategories keeps the rank, drops deleted, appends new ones', () {
      CustomCategories.put(_gym);
      final order = orderCategories(['travel', 'ghost', 'food']);
      expect(order.take(2), ['travel', 'food']);
      expect(order.contains('ghost'), isFalse);
      expect(order.toSet(), allCategories().toSet());
      expect(order.last, 'custom:gym');
    });

    test('splitCustom and customFirst separate the user categories', () {
      CustomCategories.put(_gym);
      final order = ['food', 'custom:gym', 'rent'];
      expect(splitCustom(order).custom, ['custom:gym']);
      expect(splitCustom(order).builtIn, ['food', 'rent']);
      expect(customFirst(order), ['custom:gym', 'food', 'rent']);
    });
  });

  group('category sheet', () {
    testWidgets('lists categories in the order of the rank', (t) async {
      await _open(t, rank: ['travel', 'other', 'food']);
      expect(_top(t, 'cat-travel'), lessThan(_top(t, 'cat-other')));
      expect(_top(t, 'cat-other'), lessThan(_top(t, 'cat-food')));
      expect(_top(t, 'cat-food'), lessThan(_top(t, 'cat-groceries')));
    });

    testWidgets('no custom category: no section, no pill row', (t) async {
      await _open(t);
      expect(find.text('Your categories'), findsNothing);
      expect(find.byKey(const ValueKey('cat-pills')), findsNothing);
    });

    testWidgets('custom categories sit in a pill row, not in the list', (
      t,
    ) async {
      CustomCategories.put(_gym);
      CustomCategories.put(_pets);
      await _open(t, rank: ['custom:pets', 'custom:gym']);
      expect(find.text('Your categories'), findsOneWidget);
      final row = find.byKey(const ValueKey('cat-pills'));
      expect(
        t.widget<SingleChildScrollView>(row).scrollDirection,
        Axis.horizontal,
      );
      expect(find.byKey(const ValueKey('cat-custom:gym')), findsNothing);
      expect(find.byKey(const ValueKey('cat-custom:pets')), findsNothing);
      final pets = t.getTopLeft(
        find.byKey(const ValueKey('cat-pill-custom:pets')),
      );
      final gym = t.getTopLeft(
        find.byKey(const ValueKey('cat-pill-custom:gym')),
      );
      expect(pets.dx, lessThan(gym.dx));
      expect(pets.dy, gym.dy);
      expect(_top(t, 'cat-pills'), greaterThan(_top(t, 'cat-search')));
      expect(_top(t, 'cat-pills'), lessThan(_top(t, 'cat-food')));
    });

    testWidgets('a pill pick answers with that category', (t) async {
      CustomCategories.put(_gym);
      final answers = <CategoryChoice?>[];
      await _open(t, answers: answers);
      await t.tap(find.byKey(const ValueKey('cat-pill-custom:gym')));
      await t.pumpAndSettle();
      expect(answers.single, (category: 'custom:gym', always: true));
    });

    testWidgets('searching hides the pills and lists matching customs', (
      t,
    ) async {
      CustomCategories.put(_gym);
      await _open(t);
      await _type(t, 'gy');
      expect(find.text('Your categories'), findsNothing);
      expect(find.byKey(const ValueKey('cat-pill-custom:gym')), findsNothing);
      expect(find.byKey(const ValueKey('cat-custom:gym')), findsOneWidget);
      await _type(t, '');
      expect(find.byKey(const ValueKey('cat-pill-custom:gym')), findsOneWidget);
      expect(find.byKey(const ValueKey('cat-custom:gym')), findsNothing);
    });

    testWidgets('many custom categories scroll sideways at 320 dp, 200%', (
      t,
    ) async {
      for (var i = 0; i < 8; i++) {
        CustomCategories.put(
          CustomCategory(
            id: 'custom:c$i',
            name: 'A long custom name $i',
            icon: 'pets',
            colorIndex: 0,
          ),
        );
      }
      await _open(t, size: smallPhone, textScale: 2);
      expect(t.takeException(), isNull);
      final first = find.byKey(const ValueKey('cat-pill-custom:c0'));
      expect(t.getSize(first).height, greaterThanOrEqualTo(48));
      await t.ensureVisible(find.byKey(const ValueKey('cat-pills')));
      await t.pumpAndSettle();
      final before = t.getTopLeft(first).dx;
      await t.drag(
        find.byKey(const ValueKey('cat-pills')),
        const Offset(-200, 0),
      );
      await t.pumpAndSettle();
      expect(t.getTopLeft(first).dx, lessThan(before));
      expect(t.takeException(), isNull);
    });
  });

  group('showCategoryPicker', () {
    testWidgets('shows the pills above the ranked rows', (t) async {
      CustomCategories.put(_gym);
      String? picked;
      await pumpFincy(
        t,
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => picked = await showCategoryPicker(context),
            child: const Text('open'),
          ),
        ),
        rank: ['travel', 'food'],
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(_top(t, 'cat-pills'), lessThan(_top(t, 'cat-travel')));
      expect(_top(t, 'cat-travel'), lessThan(_top(t, 'cat-food')));
      await t.tap(find.byKey(const ValueKey('cat-pill-custom:gym')));
      await t.pumpAndSettle();
      expect(picked, 'custom:gym');
    });
  });

  group('Full view back', () {
    final picks = <String>[];
    setUp(picks.clear);
    Future<void> mount(WidgetTester t, {List<String> rank = const []}) =>
        pumpFincy(
          t,
          Scaffold(
            body: FullCategoryBack(
              question: question(),
              always: true,
              onScope: (_) {},
              onBack: () {},
              onPick: picks.add,
            ),
          ),
          rank: rank,
        );

    testWidgets('orders rows by rank and shows the pill row', (t) async {
      CustomCategories.put(_pets);
      await mount(t, rank: ['travel', 'custom:pets', 'food']);
      expect(_top(t, 'cat-travel'), lessThan(_top(t, 'cat-food')));
      expect(
        find.byKey(const ValueKey('cat-pill-custom:pets')),
        findsOneWidget,
      );
      await t.tap(find.byKey(const ValueKey('cat-pill-custom:pets')));
      expect(picks, ['custom:pets']);
    });
  });

  group('Home compact back', () {
    testWidgets('typed matches follow the rank; the quick chips are kept', (
      t,
    ) async {
      await pumpFincy(
        t,
        Scaffold(
          body: CompactCategoryBack(
            question: question(likely: ['food', 'rent', 'fuel', 'health']),
            now: DateTime.utc(2026, 12, 10),
            always: true,
            onScope: (_) {},
            onBack: () {},
            onAnswer: (_, _) {},
          ),
        ),
        rank: ['other', 'food', 'travel'],
      );
      expect(find.byKey(const ValueKey('back-chip-rent')), findsOneWidget);
      await t.enterText(find.byKey(const ValueKey('back-search')), 'o');
      await t.pumpAndSettle();
      final other = t.getTopLeft(find.byKey(const ValueKey('back-chip-other')));
      final food = t.getTopLeft(find.byKey(const ValueKey('back-chip-food')));
      expect(other.dx, lessThan(food.dx));
      expect(find.byKey(const ValueKey('cat-pills')), findsNothing);
    });
  });
}
