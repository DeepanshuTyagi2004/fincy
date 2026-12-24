import 'package:fincy/widgets/list_search.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

const _field = ValueKey('list-search');
const _none = ValueKey('list-search-none');

Widget _list(List<String> items) => Scaffold(
  body: ListSearch<String>(
    items: items,
    text: (s) => s,
    builder: (context, shown) =>
        Column(children: [for (final s in shown) Text(s)]),
  ),
);

void main() {
  test('matches words in any order, in any case, without commas', () {
    expect(matchesSearch('Ramesh Kumar ₹1,240', 'kumar ram'), isTrue);
    expect(matchesSearch('Ramesh Kumar ₹1,240', '1240'), isTrue);
    expect(matchesSearch('Ramesh Kumar ₹1,240', '1,240'), isTrue);
    expect(matchesSearch('Ramesh Kumar ₹1,240', 'ramesh 99'), isFalse);
  });

  final eight = [for (var i = 1; i <= 8; i++) 'Shop $i'];

  testWidgets('shows from 8 entries on', (tester) async {
    await pumpFincy(tester, _list(eight.sublist(1)));
    expect(find.byKey(_field), findsNothing);
    await pumpFincy(tester, _list(eight));
    expect(find.byKey(_field), findsOneWidget);
    expect(find.textContaining('Shop'), findsNWidgets(8));
  });

  testWidgets('narrows, says when nothing matches, and stays when the list '
      'shrinks under it', (tester) async {
    await pumpFincy(tester, _list(eight));
    await tester.enterText(find.byKey(_field), 'shop 3');
    await tester.pump();
    expect(find.text('Shop 3'), findsOneWidget);
    expect(find.text('Shop 4'), findsNothing);

    await pumpFincy(tester, _list(eight.sublist(4)));
    expect(find.byKey(_field), findsOneWidget);
    expect(find.byKey(_none), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(_none)).data, contains('shop 3'));

    await tester.enterText(find.byKey(_field), '');
    await tester.pump();
    expect(find.byKey(_none), findsNothing);
    expect(find.textContaining('Shop'), findsNWidgets(4));
  });

  testWidgets('fits a small phone at 200% text', (tester) async {
    await pumpFincy(
      tester,
      SingleChildScrollView(
        child: Material(
          child: ListSearch<String>(
            items: eight,
            text: (s) => s,
            builder: (_, shown) =>
                Column(children: [for (final s in shown) Text(s)]),
          ),
        ),
      ),
      size: const Size(320, 640),
      textScale: 2,
    );
    await tester.enterText(find.byKey(_field), 'a long name with no match');
    await tester.pump();
    expect(find.byKey(_none), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
