import 'package:fincy/app/payee_tile.dart';
import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/features/transaction/transaction_row.dart';
import 'package:fincy/features/transaction/txn_tile.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fincy/app/providers.dart';
import 'package:go_router/go_router.dart';

import '../support/contrast.dart';
import '../support/entries.dart';
import '../support/pump_fincy.dart';
import '../support/shell_harness.dart';

final _now = DateTime.utc(2026, 12, 9, 6);
final _themes = {'dark': FincyColors.dark, 'light': FincyColors.light};

Future<void> _pump(
  WidgetTester tester,
  LedgerEntry e, {
  bool dark = true,
  Set<String>? logos,
  double textScale = 1,
  Size size = const Size(390, 844),
}) => pumpFincy(
  tester,
  Scaffold(
    body: TransactionRow(
      entry: e,
      now: _now,
      bundledLogos: logos,
      fullLogos: const {},
    ),
  ),
  dark: dark,
  textScale: textScale,
  size: size,
);

TextSpan _inner(RichText rich) =>
    (rich.text as TextSpan).children!.single as TextSpan;

/// The row's one-line subtitle: the coloured type word, then the time.
Finder _type(String text) => find.byWidgetPredicate(
  (w) =>
      w is RichText &&
      w.text.toPlainText().startsWith(text) &&
      w.text is TextSpan &&
      (w.text as TextSpan).children?.length == 1 &&
      _inner(w).children?.length == 2,
);

Color _typeColour(WidgetTester tester, String text) =>
    _inner(tester.widget<RichText>(_type(text))).children!.first.style!.color!;

Color _amountColour(WidgetTester tester, String text) => _inner(
  tester.widget<RichText>(find.text(text, findRichText: true)),
).style!.color!;

BoxDecoration _tile(WidgetTester tester) =>
    tester
            .widget<DecoratedBox>(
              find
                  .descendant(
                    of: find.byType(TxnTile),
                    matching: find.byType(DecoratedBox),
                  )
                  .first,
            )
            .decoration
        as BoxDecoration;

LedgerEntry _kind(String name) => switch (name) {
  'spend' => entry(counterparty: 'Swiggy', paise: 18900, category: 'food'),
  'received' => entry(
    counterparty: 'Aditya Sharma',
    paise: 60000,
    direction: Direction.credit,
  ),
  'transfer' => entry(
    counterparty: 'Mr Deepanshu Tyagi',
    paise: 600000,
    ledgerClass: LedgerClass.transfer,
    transfer: TransferKind.ownName,
  ),
  'bill' => entry(
    counterparty: 'HDFC card bill',
    paise: 617700,
    ledgerClass: LedgerClass.transfer,
    transfer: TransferKind.cardBill,
  ),
  _ => entry(
    counterparty: null,
    paise: 120000,
    ledgerClass: LedgerClass.needsReview,
    direction: Direction.unknown,
  ),
};

class _Router extends Fake implements GoRouter {
  final pushed = <String>[];

  @override
  Future<T?> push<T extends Object?>(String location, {Object? extra}) async {
    pushed.add(location);
    return null;
  }
}

LedgerEntry _guessed({
  int id = 4,
  String? payer = 'ACME TECH SOLUTIONS PVT LTD',
}) => entry(
  id: id,
  direction: Direction.credit,
  category: 'other_income',
  counterparty: payer,
);

Future<List<String>> _decisions(WidgetTester tester, FincyEngine engine) async {
  final rows = (await tester.runAsync(
    () => engine.database
        .customSelect('SELECT txn_id, kind, value FROM user_decisions')
        .get(),
  ))!;
  return [
    for (final r in rows)
      '${r.read<int>('txn_id')}:${r.read<String>('kind')}='
          '${r.read<String>('value')}',
  ];
}

Future<void> _pumpGuess(
  WidgetTester tester,
  LedgerEntry e,
  FincyEngine engine,
  _Router router, {
  double textScale = 1,
  Size size = const Size(390, 844),
}) => pumpFincy(
  tester,
  ProviderScope(
    overrides: [engineProvider.overrideWithValue(engine)],
    child: InheritedGoRouter(
      goRouter: router,
      child: Scaffold(
        body: TransactionRow(entry: e, now: _now, fullLogos: const {}),
      ),
    ),
  ),
  textScale: textScale,
  size: size,
);

void main() {
  group('income guess confirm button', () {
    final button = find.byKey(const ValueKey('row-confirm-guess'));

    shellTest('shows only for a guessed received payment', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      final router = _Router();
      await _pumpGuess(tester, _guessed(), engine, router);
      expect(button, findsOneWidget);
      expect(_type('Salary?'), findsOneWidget);
      for (final e in [
        _guessed(payer: null),
        entry(counterparty: 'Swiggy', category: 'food'),
        entry(
          direction: Direction.credit,
          category: 'salary',
          categorySource: CategorySource.userTxn,
        ),
      ]) {
        await _pumpGuess(tester, e, engine, router);
        expect(button, findsNothing);
      }
    });

    shellTest('tap confirms without opening the row', (tester) async {
      final handle = tester.ensureSemantics();
      final engine = await openEngine(tester, messages: sampleMessages);
      final router = _Router();
      await _pumpGuess(tester, _guessed(), engine, router);
      expect(find.bySemanticsLabel('Confirm Salary'), findsOneWidget);
      expect(tester.getSize(button).width, 48);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(await _decisions(tester, engine), ['4:category=salary']);
      expect(router.pushed, isEmpty);
      expect(find.text('Saved. This payment is now Salary.'), findsOneWidget);
      handle.dispose();
    });

    shellTest('a failed save says so', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      // Id 3 is a spend in the ledger, so a credit category is refused.
      await _pumpGuess(tester, _guessed(id: 3), engine, _Router());
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(await _decisions(tester, engine), isEmpty);
      expect(find.text('Saved. This payment is now Salary.'), findsNothing);
      expect(
        find.text('Could not save the category. Try again.'),
        findsOneWidget,
      );
    });

    shellTest('the row is plain once the ledger holds the category', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await _pumpGuess(tester, _guessed(), engine, _Router());
      await _pumpGuess(
        tester,
        entry(
          direction: Direction.credit,
          category: 'salary',
          categorySource: CategorySource.userTxn,
        ),
        engine,
        _Router(),
      );
      expect(button, findsNothing);
      expect(_typeColour(tester, 'Salary'), FincyColors.dark.txn.received);
    });

    shellTest('fits 320 dp at 1.5 text scale', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await _pumpGuess(
        tester,
        _guessed(),
        engine,
        _Router(),
        textScale: 1.5,
        size: const Size(320, 568),
      );
      expect(tester.takeException(), isNull);
      expect(button, findsOneWidget);
    });
  });

  testWidgets('a sorted credit keeps "received" in its spoken label', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      entry(
        counterparty: 'Acme',
        direction: Direction.credit,
        category: 'salary',
        categorySource: CategorySource.userTxn,
      ),
    );
    expect(_type('Salary'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp(r'^Acme, received, Salary')),
      findsOneWidget,
    );
    await _pump(
      tester,
      entry(counterparty: 'Acme', direction: Direction.credit),
    );
    expect(
      find.bySemanticsLabel(RegExp(r'^Acme, received, Other income')),
      findsOneWidget,
    );
    handle.dispose();
  });

  for (final theme in _themes.entries) {
    final dark = theme.key == 'dark';
    final c = theme.value;
    group('${theme.key} theme', () {
      test('every type colour reads on the page and card surfaces', () {
        for (final tone in [
          c.txn.spend,
          c.txn.received,
          c.txn.transfer,
          c.txn.cardBill,
          c.txn.check,
        ]) {
          for (final bg in [c.bg, c.surface, c.surface2]) {
            expect(contrastRatio(tone, bg), greaterThanOrEqualTo(4.5));
          }
        }
      });

      test('a neutral tile colour keeps its initial readable', () {
        for (final tile in c.txn.neutralTiles) {
          expect(contrastRatio(c.txn.spend, tile), greaterThanOrEqualTo(4.5));
        }
      });

      test('the amount and type word differ between spend and received', () {
        expect(c.txn.spend, isNot(c.txn.received));
      });

      testWidgets('spend: type word, minus amount, type colours', (
        tester,
      ) async {
        await _pump(tester, _kind('spend'), dark: dark);
        expect(find.text('Swiggy'), findsOneWidget);
        expect(_type('Food'), findsOneWidget);
        expect(_typeColour(tester, 'Food'), c.txn.spend);
        expect(_amountColour(tester, '−₹189'), c.txn.spend);
        expect(tester.takeException(), isNull);
      });

      testWidgets('received: teal type word and a plus amount', (tester) async {
        await _pump(tester, _kind('received'), dark: dark);
        expect(_type('From friends & family?'), findsOneWidget);
        expect(_typeColour(tester, 'From friends & family?'), c.text2);
        expect(_amountColour(tester, '+₹600'), c.txn.received);
        // Tile: the sender's initials on a tinted tile.
        expect(find.text('AS'), findsOneWidget);
        expect(
          contrastRatio(
            c.txn.received,
            Color.alphaBlend(_tile(tester).color!, c.bg),
          ),
          greaterThanOrEqualTo(4.5),
        );
      });

      testWidgets('self-transfer: arrow amount, icon tile', (tester) async {
        await _pump(tester, _kind('transfer'), dark: dark);
        expect(_type('Self-transfer'), findsOneWidget);
        expect(_typeColour(tester, 'Self-transfer'), c.txn.transfer);
        expect(_amountColour(tester, '↔ ₹6,000'), c.txn.transfer);
        expect(find.byIcon(Icons.swap_horiz_rounded), findsOneWidget);
      });

      testWidgets('card bill: amber type word and amount', (tester) async {
        await _pump(tester, _kind('bill'), dark: dark);
        expect(_type('Card bill'), findsOneWidget);
        expect(_typeColour(tester, 'Card bill'), c.txn.cardBill);
        expect(_amountColour(tester, '₹6,177'), c.txn.cardBill);
        expect(find.byIcon(Icons.credit_card_outlined), findsOneWidget);
      });

      testWidgets('check this: orange word, dashed ring, never "Unknown"', (
        tester,
      ) async {
        await _pump(tester, _kind('check'), dark: dark);
        expect(_type('Check this'), findsOneWidget);
        expect(_typeColour(tester, 'Check this'), c.txn.check);
        expect(find.byIcon(Icons.help_outline_rounded), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(TxnTile),
            matching: find.byType(CustomPaint),
          ),
          findsWidgets,
        );
        expect(find.textContaining('Unknown payee'), findsNothing);
        expect(find.text('UPI payment · HDFC'), findsOneWidget);
      });
    });
  }

  group('tile fallback order', () {
    testWidgets('a bundled logo is drawn in the ink colour on the brand tile', (
      tester,
    ) async {
      await _pump(
        tester,
        entry(merchantId: 'swiggy', merchantColor: 0xFFFC8019),
        logos: {'swiggy'},
      );
      await tester.pumpAndSettle();
      expect(find.byType(SvgPicture), findsOneWidget);
      expect(find.text('S'), findsNothing);
      expect(_tile(tester).color, const Color(0xFFFC8019));
      final svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
      expect(
        svg.colorFilter,
        ColorFilter.mode(
          TxnColors.initialOn(const Color(0xFFFC8019)),
          BlendMode.srcIn,
        ),
      );
    });

    testWidgets('a logo file that fails to load falls back to the initial', (
      tester,
    ) async {
      await _pump(
        tester,
        entry(merchantId: 'nologo', merchantColor: 0xFFFC8019),
        logos: {'nologo'},
      );
      await tester.pumpAndSettle();
      expect(find.text('S'), findsOneWidget);
    });

    testWidgets('no logo file: the initial on the brand colour', (
      tester,
    ) async {
      await _pump(
        tester,
        entry(merchantId: 'swiggy', merchantColor: 0xFFFC8019),
        logos: {},
      );
      expect(find.byType(SvgPicture), findsNothing);
      expect(_tile(tester).color, const Color(0xFFFC8019));
      final initial = tester.widget<Text>(find.text('S'));
      expect(
        initial.style!.color,
        TxnColors.initialOn(const Color(0xFFFC8019)),
      );
    });

    testWidgets('a pale brand colour takes the dark initial', (tester) async {
      await _pump(
        tester,
        entry(counterparty: 'Blinkit', merchantColor: 0xFFF8CB46),
      );
      final initial = tester.widget<Text>(find.text('B'));
      expect(initial.style!.color, TxnColors.initialDark);
      expect(
        contrastRatio(TxnColors.initialDark, const Color(0xFFF8CB46)),
        greaterThanOrEqualTo(4.5),
      );
    });

    testWidgets('no brand colour: a neutral colour from the cycle', (
      tester,
    ) async {
      await _pump(tester, entry(counterparty: 'R. Kumar'));
      final cycle = FincyColors.dark.txn.neutralTiles;
      expect(
        _tile(tester).color,
        cycle[neutralTileIndex('R. Kumar', cycle.length)],
      );
      expect(find.text('RK'), findsOneWidget);
    });

    testWidgets('the cycled colour is the same on every build', (tester) async {
      await _pump(tester, entry(counterparty: 'R. Kumar'));
      final first = _tile(tester).color;
      await _pump(tester, entry(id: 9, counterparty: 'R. Kumar'));
      expect(_tile(tester).color, first);
    });

    testWidgets('a name with no letter shows the type icon', (tester) async {
      await _pump(tester, entry(counterparty: '@@'));
      expect(find.byIcon(Icons.north_east_rounded), findsOneWidget);
    });
  });

  group('type words', () {
    testWidgets('a pattern and a manual entry say so', (tester) async {
      await _pump(
        tester,
        entry(counterparty: 'R. Kumar', category: 'food', patternId: 'p1'),
      );
      expect(_type('Food · your pattern'), findsOneWidget);
      await _pump(tester, entry(bank: manualBank, category: 'food', channels: const {}));
      expect(_type('Food · Added by you'), findsOneWidget);
    });
  });

  group('payee initials and cycle', () {
    test('initials', () {
      expect(initialsOf('Swiggy'), 'S');
      expect(initialsOf('Mr Deepanshu Tyagi'), 'MD');
      expect(initialsOf('  r. kumar '), 'RK');
      expect(initialsOf('—'), isNull);
      expect(initialsOf(null), isNull);
    });

    test('the hash is fixed and picks within the cycle', () {
      expect(stableHash(''), 0x811C9DC5);
      expect(stableHash('a'), 0xE40C292C);
      expect(neutralTileIndex('R. Kumar', 6), neutralTileIndex('R. Kumar', 6));
      expect(neutralTileIndex(null, 6), stableHash('') % 6);
      final seen = {
        for (final n in [
          'A',
          'B',
          'C',
          'D',
          'E',
          'F',
          'G',
          'H',
          'Ravi',
          'Mohan',
        ])
          neutralTileIndex(n, 6),
      };
      expect(seen.length, greaterThan(1));
    });

    test('lerp mixes every colour', () {
      final mid = TxnColors.lerp(TxnColors.dark, TxnColors.light, .5);
      expect(
        mid.spend,
        Color.lerp(TxnColors.dark.spend, TxnColors.light.spend, .5),
      );
      expect(mid.neutralTiles.length, TxnColors.dark.neutralTiles.length);
      expect(
        FincyColors.dark.lerp(FincyColors.light, 1).txn.check,
        TxnColors.light.check,
      );
      expect(
        FincyColors.dark.copyWith(txn: TxnColors.light).txn,
        TxnColors.light,
      );
    });
  });

  group('edge cases', () {
    testWidgets('large text, long payee and a huge amount do not overflow', (
      tester,
    ) async {
      await _pump(
        tester,
        entry(
          counterparty: 'A very long merchant name that keeps going and going',
          paise: 99999999999,
        ),
        textScale: 2,
        size: smallPhone,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('screen reader gets payee, type, when and the amount', (
      tester,
    ) async {
      await _pump(tester, _kind('spend'));
      expect(find.bySemanticsLabel(RegExp('Swiggy, Food, .*')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('minus 189 rupees')), findsOneWidget);
    });
  });

  testWidgets('a row Fincy is unsure about says so; a confirmed one does not', (
    tester,
  ) async {
    await _pump(tester, entry(unsure: true));
    expect(find.textContaining('Unsure', findRichText: true), findsOneWidget);
    await _pump(tester, entry(unsure: true, looksRight: true));
    expect(find.textContaining('Unsure', findRichText: true), findsNothing);
    await _pump(tester, entry(unsure: true, excluded: true));
    expect(find.textContaining('Unsure', findRichText: true), findsNothing);
  });
}
