import 'package:fincy/app/providers.dart';
import 'package:fincy/app/mask_amounts.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/app/theme/fincy_theme.dart';
import 'package:fincy/features/insights/pattern_rows.dart';
import 'package:fincy/features/linked/link_suggestion_card.dart';
import 'package:fincy/features/linked/linked_providers.dart';
import 'package:fincy/features/linked/linked_suggestions_page.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:fincy/widgets/amount_text.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/entries.dart';
import '../../support/pump_fincy.dart';

LedgerEntry _entry(int id, int paise, Direction d, DateTime at) => LedgerEntry(
  id: id,
  amount: Paise(paise),
  direction: d,
  ledgerClass: d == Direction.credit ? LedgerClass.income : LedgerClass.spend,
  occurredAt: at,
  bank: 'HDFC',
  method: PaymentMethod.upi,
  counterparty: 'x',
);

/// Dates in IST: 12:00 UTC is 17:30 IST on the same day.
DateTime _d(int month, int day) => DateTime.utc(2026, month, day, 12);

LinkSuggestion _s({
  int id = 7,
  String who = 'Aditya Sharma',
  DateTime? from,
  DateTime? to,
  int net = 250000,
  Direction dir = Direction.credit,
}) => LinkSuggestion(
  id: id,
  counterparty: who,
  members: [
    _entry(id * 10 + 1, 50000, Direction.credit, from ?? _d(12, 3)),
    _entry(id * 10 + 2, 60000, Direction.debit, from ?? _d(12, 3)),
    _entry(id * 10 + 3, 200000, Direction.credit, to ?? _d(12, 7)),
  ],
  net: Paise(net),
  netDirection: dir,
);

Future<GoRouter> _pump(
  WidgetTester tester,
  Widget child,
  List<LinkSuggestion> suggestions, {
  bool dark = true,
  double textScale = 1,
  Size size = const Size(390, 844),
  List<LedgerEntry> ledger = const [],
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(body: child),
      ),
      GoRoute(
        path: Routes.linked,
        builder: (_, _) => const Scaffold(body: Text('LIST PAGE')),
      ),
      GoRoute(
        path: Routes.linkedGroup,
        builder: (_, state) =>
            Scaffold(body: Text('GROUP ${state.pathParameters['id']}')),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        linkSuggestionsProvider.overrideWith((_) => Stream.value(suggestions)),
        // The silk would never settle.
        ambientMotionProvider.overrideWithValue(false),
        ledgerOf(ledger),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        theme: FincyTheme.light(),
        darkTheme: FincyTheme.dark(),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: app!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

Finder _text(String t) => find.text(t, findRichText: true);

final _field = find.byKey(const ValueKey('list-search'));
final _none = find.byKey(const ValueKey('list-search-none'));

void main() {
  test('the linked token carries no category colour in either theme', () {
    expect(TxnColors.dark.linked, const Color(0xFFA8A8A8));
    expect(TxnColors.light.linked, const Color(0xFF5E5850));
  });

  group('LinkDeckCard', () {
    testWidgets('a suggestion of money in only still has a face', (
      tester,
    ) async {
      final s = LinkSuggestion(
        id: 3,
        counterparty: 'Asha',
        members: [
          _entry(31, 50000, Direction.credit, _d(12, 3)),
          _entry(32, 60000, Direction.credit, _d(12, 4)),
        ],
        net: const Paise(110000),
        netDirection: Direction.credit,
      );
      await _pump(tester, LinkDeckCard(suggestion: s), const []);
      expect(tester.takeException(), isNull);
      expect(_text('Asha'), findsOneWidget);
      expect(find.textContaining('1,100'), findsOneWidget);
    });

    testWidgets('shows person, count and net, and opens the group', (
      tester,
    ) async {
      await _pump(tester, LinkDeckCard(suggestion: _s()), const []);
      expect(_text('Aditya Sharma'), findsOneWidget);
      expect(_text('3 payments · ₹2,500'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('Aditya Sharma, 3 payments.*Net')),
        findsOneWidget,
      );
      await tester.tap(find.byType(LinkDeckCard));
      await tester.pumpAndSettle();
      expect(_text('GROUP 7'), findsOneWidget);
    });

    testWidgets('hidden amounts leave the net off the tile', (tester) async {
      await _pump(
        tester,
        AmountMask(masked: true, child: LinkDeckCard(suggestion: _s())),
        const [],
      );
      expect(_text('3 payments · ₹ ••••'), findsOneWidget);
      expect(find.textContaining('2,500', findRichText: true), findsNothing);
    });

    testWidgets('a settled group shows Settled', (tester) async {
      await _pump(
        tester,
        LinkDeckCard(suggestion: _s(net: 0, dir: Direction.unknown)),
        const [],
      );
      expect(_text('3 payments · Settled · ₹0'), findsOneWidget);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('text ${scale}x on 320 dp, a very long name', (tester) async {
        await _pump(
          tester,
          SingleChildScrollView(
            child: LinkDeckCard(
              suggestion: _s(
                who: 'Venkata Subramanian Ramachandran Iyer',
                net: 9999999999,
              ),
            ),
          ),
          const [],
          textScale: scale,
          size: smallPhone,
        );
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('LinkedSuggestionsPage', () {
    testWidgets('lists one deck card per suggestion', (tester) async {
      await _pump(tester, LinkedSuggestionsPage(), [
        _s(),
        _s(id: 8, who: 'Rohit Verma'),
      ]);
      expect(find.byType(LinkDeckCard), findsNWidgets(2));
      await tester.ensureVisible(find.text('Rohit Verma'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rohit Verma'));
      await tester.pumpAndSettle();
      expect(_text('GROUP 8'), findsOneWidget);
    });
  });

  group('masked amounts', () {
    const masked =
        r'Aditya Sharma, 3 payments that look like one, amount hidden';

    testWidgets('the big card does not speak the net', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        AmountMask(masked: true, child: LinkDeckCard(suggestion: _s())),
        const [],
      );
      expect(find.bySemanticsLabel(RegExp(masked)), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Net|2,500')), findsNothing);
      handle.dispose();
    });

    testWidgets('the Home mini card does not speak the net', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        AmountMask(masked: true, child: LinkSuggestionSection()),
        [_s()],
      );
      expect(find.bySemanticsLabel(RegExp(masked)), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Net|2,500')), findsNothing);
      handle.dispose();
    });
  });

  group('LinkSuggestionSection', () {
    testWidgets('hidden when there are none', (tester) async {
      await _pump(tester, LinkSuggestionSection(), const []);
      expect(find.text('Linked payments?'), findsNothing);
      expect(find.byType(SingleChildScrollView), findsNothing);
    });

    testWidgets('header, See all, one card each, taps open pages', (
      tester,
    ) async {
      final router = await _pump(tester, const LinkSuggestionSection(), [
        _s(),
        _s(id: 8, who: 'Rohit Verma', net: 0, dir: Direction.unknown),
      ]);
      expect(_text('Linked payments?'), findsOneWidget);
      expect(_text('See all 2'), findsOneWidget);
      expect(find.byKey(const ValueKey('link-mini-7')), findsOneWidget);
      expect(find.byKey(const ValueKey('link-mini-8')), findsOneWidget);
      expect(_text('3–7 DEC · 3'), findsNWidgets(2));
      expect(_text('Aditya Sharma'), findsOneWidget);
      expect(_text('+₹2,500'), findsOneWidget);
      expect(_text('NET'), findsNothing);
      expect(_text('net'), findsNWidgets(2));
      expect(
        tester
            .widget<AmountText>(
              find.descendant(
                of: find.byKey(const ValueKey('link-mini-7')),
                matching: find.byType(AmountText),
              ),
            )
            .color,
        isNull,
      );

      await tester.tap(find.byKey(const ValueKey('link-mini-7')));
      await tester.pumpAndSettle();
      expect(_text('GROUP 7'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('link-see-all')));
      await tester.pumpAndSettle();
      expect(_text('LIST PAGE'), findsOneWidget);
    });

    testWidgets('each mini card is a small stack: two edges, not clipped', (
      tester,
    ) async {
      await _pump(tester, const LinkSuggestionSection(), [
        _s(),
        _s(id: 8, who: 'Rohit Verma', net: 0, dir: Direction.unknown),
      ]);
      final row = tester.getRect(find.byType(IntrinsicHeight).first);
      for (final id in [7, 8]) {
        final mini = find.byKey(ValueKey('link-mini-$id'));
        final e0 = find.descendant(
          of: mini,
          matching: find.byKey(const ValueKey('deck-edge-0')),
        );
        final e1 = find.descendant(
          of: mini,
          matching: find.byKey(const ValueKey('deck-edge-1')),
        );
        expect(e0, findsOneWidget);
        expect(e1, findsOneWidget);
        final card = tester.getRect(
          find.descendant(of: mini, matching: find.byType(PatternSurface)),
        );
        expect(tester.getRect(e0).top, card.bottom);
        expect(tester.getRect(e1).top, tester.getRect(e0).bottom);
        double face(Finder edge) => tester
            .getSize(
              find.descendant(of: edge, matching: find.byType(DecoratedBox)),
            )
            .width;
        expect(face(e1), lessThan(face(e0)));
        expect(tester.getRect(e1).bottom, lessThanOrEqualTo(row.bottom));
      }
    });

    testWidgets('swipes sideways to reach later cards', (tester) async {
      await _pump(tester, const LinkSuggestionSection(), [
        for (var i = 1; i <= 5; i++) _s(id: i, who: 'Person $i'),
      ], size: smallPhone);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('link-mini-5'))).dx,
        greaterThan(smallPhone.width),
      );
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(-900, 0),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('link-mini-5'))).dx,
        lessThan(smallPhone.width),
      );
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('text ${scale}x on 320 dp, light: no overflow', (
        tester,
      ) async {
        await _pump(
          tester,
          const SingleChildScrollView(
            child: LinkSuggestionSection(padding: EdgeInsets.all(16)),
          ),
          [
            _s(who: 'Venkata Subramanian Ramachandran Iyer', net: 9999999999),
            _s(id: 8),
          ],
          dark: false,
          textScale: scale,
          size: smallPhone,
        );
        expect(tester.takeException(), isNull);
        expect(_text('Linked payments?'), findsOneWidget);
      });
    }
  });

  for (final count in [7, 8]) {
    testWidgets('$count sets and counted groups: search from 8 on', (
      tester,
    ) async {
      await _pump(
        tester,
        const LinkedSuggestionsPage(),
        [for (var i = 1; i <= count; i++) _s(id: i, who: 'Person$i')],
        ledger: [
          for (var i = 1; i <= count; i++)
            entry(
              id: 200 + i,
              counterparty: 'Friend$i',
              groupId: 200 + i,
              groupStatus: GroupStatus.clubbed,
              groupRole: GroupRole.anchor,
            ),
        ],
        size: const Size(390, 3000),
      );
      if (count < 8) {
        expect(_field, findsNothing);
        return;
      }
      expect(_field, findsNWidgets(2));
      await tester.enterText(_field.first, 'person3');
      await tester.pumpAndSettle();
      expect(_text('Person3'), findsOneWidget);
      expect(_text('Person4'), findsNothing);
      await tester.enterText(_field.last, 'friend5');
      await tester.pumpAndSettle();
      expect(_text('Friend5'), findsOneWidget);
      expect(_text('Friend4'), findsNothing);
      await tester.enterText(_field.last, 'zzzz');
      await tester.pumpAndSettle();
      expect(_none, findsOneWidget);
    });
  }
}
