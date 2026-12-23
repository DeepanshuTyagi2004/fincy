import 'package:fincy/widgets/fincy_check.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/theme/fincy_theme.dart';
import 'package:fincy/features/linked/link_suggestion_card.dart';
import 'package:fincy/features/linked/linked_group_page.dart';
import 'package:fincy/features/linked/linked_providers.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// #130: every payment row opens its detail; rows with a checkbox split the
/// tick from the open.
final _now = DateTime.utc(2026, 12, 9, 6);

LedgerEntry _m(int id, Direction d, int paise, DateTime at, GroupStatus? s) =>
    LedgerEntry(
      id: id,
      amount: Paise(paise),
      direction: d,
      ledgerClass: d == Direction.debit
          ? LedgerClass.spend
          : LedgerClass.income,
      occurredAt: at,
      bank: 'HDFC',
      method: PaymentMethod.upi,
      counterparty: 'Aditya Sharma',
      groupId: 7,
      groupStatus: s,
      channels: const {Channel.sms},
    );

LinkSuggestion _group(GroupStatus? s) => LinkSuggestion(
  id: 7,
  counterparty: 'Aditya Sharma',
  members: [
    _m(1, Direction.credit, 50000, DateTime.utc(2026, 12, 3, 9, 30), s),
    _m(2, Direction.debit, 60000, DateTime.utc(2026, 12, 4, 5, 30), s),
  ],
  net: const Paise(10000),
  netDirection: Direction.debit,
);

/// Pumps [home] under a router whose `/txn/:id` shows "detail id".
Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  List<Override> overrides = const [],
}) async {
  tester.view
    ..physicalSize = const Size(390, 844)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => home),
      GoRoute(
        path: '/txn/:id',
        builder: (_, state) =>
            Scaffold(body: Text('detail ${state.pathParameters['id']}')),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [nowProvider.overrideWithValue(_now), ...overrides],
      child: MaterialApp.router(
        routerConfig: router,
        theme: FincyTheme.dark(),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _group7(WidgetTester tester, GroupStatus? s) => _pump(
  tester,
  const LinkedGroupPage(id: 7),
  overrides: [
    linkedGroupProvider(7).overrideWith((ref) async => _group(s)),
    groupCandidatesProvider(7).overrideWith(
      (ref) async => [
        _m(9, Direction.debit, 70000, DateTime.utc(2026, 12, 6, 7), s),
      ],
    ),
  ],
);

Finder _body(String key, int id) => find.descendant(
  of: find.byKey(ValueKey('$key-$id')),
  matching: find.textContaining('Aditya'),
);

/// Pops the detail (the test route has no back button).
Future<void> _back(WidgetTester tester) async {
  tester.state<NavigatorState>(find.byType(Navigator).first).pop();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('suggested group: checkbox toggles, body opens, ticks stay', (
    tester,
  ) async {
    await _group7(tester, GroupStatus.suggested);
    final check = find.byKey(const ValueKey('linked-check-1'));
    expect(tester.widget<FincyCheck>(check).value, isTrue);
    expect(tester.getSize(check).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(check).height, greaterThanOrEqualTo(48));
    await tester.tap(check);
    await tester.pump();
    expect(tester.widget<FincyCheck>(check).value, isFalse);
    expect(find.textContaining('detail'), findsNothing);

    await tester.tap(_body('link-member', 2));
    await tester.pumpAndSettle();
    expect(find.text('detail 2'), findsOneWidget);

    await _back(tester);
    await tester.pumpAndSettle();
    expect(tester.widget<FincyCheck>(check).value, isFalse);
    expect(
      tester
          .widget<FincyCheck>(find.byKey(const ValueKey('linked-check-2')))
          .value,
      isTrue,
    );
  });

  testWidgets('suggested row is a button Open payment, tick its own control', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _group7(tester, GroupStatus.suggested);
    expect(
      find.bySemanticsLabel(
        RegExp(r'^Open payment (Received from|Paid to) Aditya Sharma'),
      ),
      findsNWidgets(2),
    );
    expect(find.bySemanticsLabel('Include this payment'), findsNWidgets(2));
    handle.dispose();
  });

  for (final s in [GroupStatus.clubbed, null]) {
    testWidgets('${s ?? 'kept separate'} group row opens its payment', (
      tester,
    ) async {
      await _group7(tester, s);
      await tester.tap(_body('linked-member', 1));
      await tester.pumpAndSettle();
      expect(find.text('detail 1'), findsOneWidget);
    });
  }

  testWidgets('Add payment sheet: the row opens, the add button stays 48', (
    tester,
  ) async {
    await _group7(tester, GroupStatus.clubbed);
    await tester.tap(find.byKey(const ValueKey('link-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('candidate-open-9')));
    await tester.pumpAndSettle();
    expect(find.text('detail 9'), findsOneWidget);
    await _back(tester);
    await tester.pumpAndSettle();
    final add = find.byKey(const ValueKey('link-candidate-9'));
    expect(add, findsOneWidget);
    expect(tester.getSize(add).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(add).height, greaterThanOrEqualTo(48));
  });

  testWidgets('suggestion card: checkbox toggles, row opens, ticks stay', (
    tester,
  ) async {
    await _pump(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: LinkSuggestionCard(
            suggestion: _group(GroupStatus.suggested),
            onClub: (_) {},
            onKeepSeparate: () {},
          ),
        ),
      ),
    );
    final check = find.byKey(const ValueKey('link-check-1'));
    await tester.tap(check);
    await tester.pump();
    expect(tester.widget<Checkbox>(check).value, isFalse);
    expect(find.textContaining('detail'), findsNothing);

    await tester.tap(find.text('4 Dec 2026'));
    await tester.pumpAndSettle();
    expect(find.text('detail 2'), findsOneWidget);
    await _back(tester);
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(check).value, isFalse);
  });
}
