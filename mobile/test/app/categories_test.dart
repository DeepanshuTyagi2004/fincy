import 'package:fincy_engine/fincy_engine.dart'
    show CustomSubcategory, incomeCategoryKeys;
import 'package:fincy_engine/src/classify/merchants.dart' show categoryKeys;
import 'package:flutter/material.dart' show Icons;
import 'package:fincy/app/categories.dart';
import 'package:fincy/app/subcategories.dart';
import 'package:fincy/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every category has a distinct display name', () {
    final l10n = AppLocalizationsEn();
    final names = {for (final c in kCategories) categoryLabel(l10n, c)};
    expect(names, hasLength(kCategories.length));
    expect(categoryLabel(l10n, 'personal_transfer'), 'Personal transfer');
    expect(categoryLabel(l10n, 'custom'), 'Custom');
    expect(categoryLabel(l10n, 'health'), 'Health');
    expect(categoryLabel(l10n, 'investments'), 'Investments');
    expect(categoryIcon('health'), Icons.local_hospital_outlined);
    expect(categoryIcon('investments'), Icons.trending_up_rounded);
    expect(kCategories.last, 'other');
  });

  test(
    'the spending categories match the engine and each has its own icon',
    () {
      expect(kCategories, categoryKeys.toList());
      final icons = {for (final c in kCategories) categoryIcon(c)};
      expect(icons, hasLength(kCategories.length));
      for (final c in kCategories.where((c) => c != 'other')) {
        expect(categoryIcon(c), isNot(Icons.tag_rounded), reason: c);
      }
    },
  );

  test(
    'the income categories match the engine and each has a name and icon',
    () {
      final l10n = AppLocalizationsEn();
      expect(kIncomeCategories.toSet(), incomeCategoryKeys);
      expect(
        [for (final c in kIncomeCategories) categoryLabel(l10n, c)],
        [
          'Salary',
          'Refund',
          'Interest',
          'Cashback',
          'Investment returns',
          'From friends & family',
          'Other income',
        ],
      );
      final icons = {for (final c in kIncomeCategories) categoryIcon(c)};
      expect(icons, hasLength(kIncomeCategories.length));
      expect(icons, isNot(contains(Icons.tag_rounded)));
      expect(
        kIncomeCategories.toSet().intersection(kCategories.toSet()),
        isEmpty,
      );
    },
  );

  test('incomeChoices puts the guess first and keeps the rest in order', () {
    expect(incomeChoices(null), kIncomeCategories);
    expect(incomeChoices('food'), kIncomeCategories);
    expect(incomeChoices('from_people').first, 'from_people');
    expect(incomeChoices('from_people'), hasLength(kIncomeCategories.length));
    expect(incomeChoices('salary'), kIncomeCategories);
  });

  test('a pick is labelled by category and subcategory; an unknown or deleted '
      'one reads as the category', () {
    expect(
      categoryLabel(AppLocalizationsEn(), 'transport/auto'),
      'Transport · Auto',
    );
    expect(
      categoryLabel(AppLocalizationsEn(), 'transport/rocket'),
      'Transport',
    );
    expect(categoryIcon('transport/auto'), categoryIcon('transport'));
    const mine = CustomSubcategory(
      id: 'custom:1',
      category: 'gifts',
      name: 'Birthday',
    );
    CustomSubcategories.put(mine);
    CustomSubcategories.put(
      const CustomSubcategory(id: 'custom:2', category: 'gifts', name: 'Eid'),
    );
    expect(subcategoriesOf('gifts'), ['custom:1', 'custom:2']);
    expect(
      categoryLabel(AppLocalizationsEn(), 'gifts/custom:1'),
      'Gifts · Birthday',
    );
    CustomSubcategories.remove(mine.id);
    expect(subcategoriesOf('gifts'), ['custom:2']);
    expect(categoryLabel(AppLocalizationsEn(), 'gifts/custom:1'), 'Gifts');
    CustomSubcategories.clear();
  });
}
