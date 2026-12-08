import 'package:flutter/material.dart' show Icons;
import 'package:fincy/app/categories.dart';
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
}
