import 'package:fincy/features/splits/splits_widgets.dart';
import 'package:fincy/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final l10n = AppLocalizationsEn();

  test('balanceCaption says who owes, or that it is settled', () {
    expect(balanceCaption(l10n, 100), l10n.splitsOwesYou);
    expect(balanceCaption(l10n, -100), l10n.splitsYouOweThem);
    expect(balanceCaption(l10n, 0), l10n.splitsSettledUp);
  });
}
