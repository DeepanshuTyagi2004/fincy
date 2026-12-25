import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/features/linked/linked_group_widgets.dart';
import 'package:fincy/features/sorting/ask_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

void main() {
  Widget row(VoidCallback onOpen) => Scaffold(
    body: AskRow(
      who: 'Ramesh',
      when: '2 pm',
      amount: '₹12,34,567.89',
      question: 'What was this for?',
      why: '',
      actions: const [],
      onOpen: onOpen,
    ),
  );

  testWidgets('the payee opens from a full-size tap target', (tester) async {
    var opened = 0;
    await pumpFincy(tester, row(() => opened++));
    final target = find.ancestor(
      of: find.text('Ramesh'),
      matching: find.byType(InkWell),
    );
    expect(
      tester.getSize(target).height,
      greaterThanOrEqualTo(Space.minTarget),
    );
    await tester.tap(target);
    expect(opened, 1);
  });

  testWidgets('large text keeps the amount on one line', (tester) async {
    await pumpFincy(
      tester,
      row(() {}),
      textScale: 2,
      size: const Size(240, 640),
    );
    expect(tester.widget<Text>(find.text('₹12,34,567.89')).maxLines, 1);
    expect(
      find.ancestor(
        of: find.text('₹12,34,567.89'),
        matching: find.byType(FittedBox),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('large text puts the linked buttons over each other', (
    tester,
  ) async {
    for (final scale in [1.0, 2.0]) {
      await pumpFincy(
        tester,
        const Scaffold(
          bottomNavigationBar: LinkedBottomBar(
            ghost: Text('Keep'),
            primary: Text('Club'),
          ),
        ),
        textScale: scale,
      );
      expect(
        tester.getRect(find.text('Club')).bottom <=
            tester.getRect(find.text('Keep')).top,
        scale == 2,
      );
    }
  });
}
