import 'package:fincy/features/splits/splits_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

FakeApi _api({int owed = 124000, int owe = 0, int lent = 50000}) =>
    splitsApi()..on(
      'GET',
      '/v1/balances/summary',
      (_) => FakeReply(200, {
        'owedToYouPaise': owed,
        'youOwePaise': owe,
        'lentThisMonthPaise': lent,
        'borrowedThisMonthPaise': 0,
      }),
    );

void main() {
  shellTest('splits header shows owed, lent this month, hides you owe at 0', (
    tester,
  ) async {
    await openSplits(tester, _api());
    expect(find.byType(SplitsPage), findsOneWidget);
    expect(find.text('Owed to you'), findsOneWidget);
    expect(find.text('Lent this month'), findsOneWidget);
    expect(find.text('+₹1,240', findRichText: true), findsWidgets);
    expect(find.text('₹500', findRichText: true), findsWidgets);
    // Only Priya's row says "You owe", not the header.
    expect(find.text('You owe'), findsOneWidget);
  });

  shellTest('splits header shows you owe when above 0', (tester) async {
    await openSplits(tester, _api(owe: 35000));
    expect(find.text('You owe'), findsNWidgets(2));
  });

  shellTest('home chip shows when owed > 0 and opens splits', (tester) async {
    await openSplits(tester, _api(), location: '/home');
    final chip = find.byKey(const ValueKey('owed-chip'));
    expect(chip, findsOneWidget);
    expect(find.text('Owed to you ₹1,240'), findsOneWidget);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(find.byType(SplitsPage), findsOneWidget);
    expect(find.text('Owed to you'), findsOneWidget);
  });

  shellTest('home chip hidden at 0', (tester) async {
    await openSplits(tester, _api(owed: 0), location: '/home');
    expect(find.byKey(const ValueKey('owed-chip')), findsNothing);
  });

  shellTest('home chip hidden on error', (tester) async {
    await openSplits(tester, splitsApi(), location: '/home');
    expect(find.byKey(const ValueKey('owed-chip')), findsNothing);
  });
}
