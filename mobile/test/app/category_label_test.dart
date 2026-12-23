import 'package:fincy/app/categories.dart';
import 'package:fincy/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every category has a name, an unknown one is capitalised', () {
    final l10n = AppLocalizationsEn();
    for (final c in kCategories) {
      expect(categoryLabel(l10n, c), isNot(c));
    }
    expect(categoryLabel(l10n, 'unknown'), 'Unknown');
  });
}
