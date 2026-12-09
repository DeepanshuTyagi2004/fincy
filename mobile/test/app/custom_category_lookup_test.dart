import 'package:fincy/app/categories.dart';
import 'package:fincy/app/theme/category_tokens.dart';
import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/l10n/gen/app_localizations_en.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/contrast.dart';

void main() {
  final l10n = AppLocalizationsEn();
  const pets = CustomCategory(
    id: 'custom:1',
    name: 'Pets',
    icon: 'pets',
    colorIndex: 2,
  );

  setUp(CustomCategories.clear);
  tearDown(CustomCategories.clear);

  test('a custom category has its name, icon and place in the list', () {
    CustomCategories.replace([pets]);
    expect(categoryLabel(l10n, 'custom:1'), 'Pets');
    expect(categoryIcon('custom:1'), Icons.pets_outlined);
    expect(allCategories(), [...kCategories, 'custom:1']);
    expect(CustomCategories.of('custom:1'), pets);
    expect(CustomCategories.all, [pets]);
    CustomCategories.remove('custom:1');
    expect(CustomCategories.ids, isEmpty);
    CustomCategories.put(pets);
    expect(CustomCategories.ids, ['custom:1']);
  });

  test('an unknown custom id reads as Other with a plain icon', () {
    expect(categoryLabel(l10n, 'custom:gone'), 'Other');
    expect(categoryIcon('custom:gone'), Icons.tag_rounded);
    CustomCategories.put(
      const CustomCategory(
        id: 'custom:2',
        name: 'X',
        icon: 'no-such-icon',
        colorIndex: 0,
      ),
    );
    expect(categoryIcon('custom:2'), Icons.tag_rounded);
  });

  testWidgets('only a custom category has a colour', (tester) async {
    CustomCategories.replace([pets]);
    late BuildContext dark;
    late BuildContext light;
    Widget app(Brightness b, void Function(BuildContext) grab) => MaterialApp(
      theme: ThemeData(brightness: b),
      home: Builder(
        builder: (c) {
          grab(c);
          return const SizedBox();
        },
      ),
    );
    await tester.pumpWidget(app(Brightness.dark, (c) => dark = c));
    expect(categoryColor(dark, 'food'), isNull);
    expect(categoryColor(dark, 'custom:1'), CategoryPalette.dark[2]);
    await tester.pumpWidget(app(Brightness.light, (c) => light = c));
    await tester.pumpAndSettle();
    expect(categoryColor(light, 'custom:1'), CategoryPalette.light[2]);
  });

  test('every palette colour reads as an icon on its card (3:1)', () {
    expect(CategoryPalette.dark, hasLength(CategoryPalette.length));
    expect(CategoryPalette.light, hasLength(CategoryPalette.length));
    for (final c in CategoryPalette.dark) {
      expect(
        contrastRatio(c, FincyColors.dark.surface),
        greaterThanOrEqualTo(3),
        reason: '$c',
      );
    }
    for (final c in CategoryPalette.light) {
      expect(
        contrastRatio(c, FincyColors.light.surface),
        greaterThanOrEqualTo(3),
        reason: '$c',
      );
    }
    // A slot out of range wraps instead of throwing.
    expect(
      CategoryPalette.of(Brightness.dark, CategoryPalette.length),
      CategoryPalette.dark.first,
    );
  });

  test('about thirty icons to choose from, the default among them', () {
    expect(kCategoryIcons.length, inInclusiveRange(28, 32));
    expect(kCategoryIcons, contains(kDefaultCategoryIcon));
  });
}
