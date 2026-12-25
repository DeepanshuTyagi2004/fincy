import 'package:fincy/features/splits/group_filters.dart';
import 'package:fincy/features/splits/splits_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

Expense _split({
  String payer = meId,
  String on = '2026-12-05',
  int paise = 324000,
}) => Expense.fromJson({
  ...expense(paise: paise, payer: payer),
  'occurredOn': on,
});

void main() {
  final today = DateTime(2026, 12, 10);
  bool matches(GroupFilter filter, Expense e, {Set<String>? open}) =>
      filter.matchesSplit(
        e,
        me: meId,
        today: today,
        title: e.note!,
        payerName: e.payerUserId == meId ? 'You' : 'Rohan Mehta',
        openWith: open ?? {rohanId},
      );

  test('search reads the title, the payer and the amount', () {
    for (final q in ['bescom', 'you', '3240', '3,240', 'Dec 2026']) {
      expect(matches(GroupFilter(query: q), _split()), isTrue, reason: q);
    }
    expect(matches(const GroupFilter(query: 'cab'), _split()), isFalse);
  });

  test('who paid and the date narrow the list', () {
    const rohan = GroupFilter(payerId: rohanId);
    expect(matches(rohan, _split()), isFalse);
    expect(matches(rohan, _split(payer: rohanId)), isTrue);
    const week = GroupFilter(when: GroupWhen.week);
    expect(matches(week, _split(on: '2026-12-04')), isTrue);
    expect(matches(week, _split(on: '2026-12-03')), isFalse);
    final range = GroupFilter(
      when: GroupWhen.range,
      range: DateTimeRange(
        start: DateTime(2026, 12, 1),
        end: DateTime(2026, 12, 5),
      ),
    );
    expect(matches(range, _split()), isTrue);
    expect(matches(range, _split(on: '2026-12-06')), isFalse);
  });

  test('unsettled keeps only splits with someone still open', () {
    const filter = GroupFilter(unsettled: true);
    expect(matches(filter, _split()), isTrue);
    expect(matches(filter, _split(), open: {}), isFalse);
    expect(matches(filter, _split(payer: rohanId)), isTrue);
    expect(matches(filter, _split(payer: rohanId), open: {priyaId}), isFalse);
  });

  shellTest('the group page searches, filters by payer and clears', (
    tester,
  ) async {
    final api = splitsApi(
      detail: groupDetail(
        expenses: [
          expense(),
          expense(id: 'e2', note: 'Cab home', payer: rohanId),
        ],
      ),
    );
    await openSplits(tester, api, location: '/group/$flatId');
    expect(find.text('Cab home'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('group-search')), 'cab');
    await tester.pumpAndSettle();
    expect(find.text('Cab home'), findsOneWidget);
    expect(find.text('BESCOM electricity'), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('group-search')), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No matches'), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const ValueKey('group-filter-clear')),
    );
    await tester.tap(find.byKey(const ValueKey('group-filter-clear')));
    await tester.pumpAndSettle();
    expect(find.text('BESCOM electricity'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('group-filter-who')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rohan Mehta').last);
    await tester.pumpAndSettle();
    // The filter's chip and the row.
    expect(find.text('Rohan Mehta paid'), findsNWidgets(2));
    expect(find.text('Cab home'), findsOneWidget);
    expect(find.text('BESCOM electricity'), findsNothing);
  });
}
