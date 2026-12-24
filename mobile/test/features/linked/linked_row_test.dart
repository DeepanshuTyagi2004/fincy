import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/features/linked/linked_providers.dart';
import 'package:fincy/features/transaction/entry_display.dart';
import 'package:fincy/features/transaction/transaction_row.dart';
import 'package:fincy/features/transaction/txn_tile.dart';
import 'package:fincy/widgets/fincy_icon_button.dart' show thinIcon;
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/contrast.dart';
import '../../support/entries.dart';
import '../../support/pump_fincy.dart';

final _now = DateTime.utc(2026, 12, 9, 6);

LedgerEntry _grouped({
  int id = 1,
  int paise = 10000,
  Direction direction = Direction.debit,
  LedgerClass? ledgerClass,
  GroupStatus? status = GroupStatus.clubbed,
  GroupRole? role = GroupRole.anchor,
  int groupId = 4,
}) => LedgerEntry(
  id: id,
  amount: Paise(paise),
  direction: direction,
  ledgerClass:
      ledgerClass ??
      switch (direction) {
        Direction.debit => LedgerClass.spend,
        Direction.credit => LedgerClass.income,
        Direction.unknown => LedgerClass.grouped,
      },
  occurredAt: DateTime.utc(2026, 12, 8, 16),
  bank: 'HDFC',
  method: PaymentMethod.upi,
  counterparty: 'Ravi Kumar',
  groupId: groupId,
  groupStatus: status,
  groupRole: role,
);

Future<void> _pump(
  WidgetTester tester,
  LedgerEntry e, {
  bool dark = true,
  int? count = 3,
  double textScale = 1,
  Size size = const Size(390, 844),
}) => pumpFincy(
  tester,
  Scaffold(
    body: TransactionRow(entry: e, now: _now, linkedCount: count),
  ),
  dark: dark,
  textScale: textScale,
  size: size,
);

Finder _text(String t) => find.text(t, findRichText: true);

/// The colour of the amount [text].
Color? _amountColour(WidgetTester tester, String text) =>
    (tester.widget<RichText>(_text(text)).text as TextSpan)
        .children!
        .single
        .style
        ?.color;

BoxDecoration _tileDecoration(WidgetTester tester) =>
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

void main() {
  testWidgets('a linked group and a nameless payment have an icon', (
    tester,
  ) async {
    LedgerEntry nameless(Direction direction, PaymentMethod method) =>
        entry(direction: direction, counterparty: null, method: method);
    await pumpFincy(tester, TxnTile(entry: _grouped()));
    expect(find.byIcon(thinIcon(Icons.link_rounded)), findsOneWidget);
    expect(
      nameless(Direction.credit, PaymentMethod.upi).icon,
      Icons.account_balance_wallet_outlined,
    );
    expect(
      nameless(Direction.debit, PaymentMethod.card).icon,
      Icons.credit_card_outlined,
    );
    expect(
      nameless(Direction.debit, PaymentMethod.other).icon,
      Icons.receipt_long_outlined,
    );
    // A sender with no letter to draw.
    await pumpFincy(
      tester,
      TxnTile(
        entry: entry(direction: Direction.credit, counterparty: '***'),
      ),
    );
    expect(
      find.byIcon(thinIcon(Icons.account_balance_wallet_outlined)),
      findsOneWidget,
    );
  });

  for (final theme in {'dark': true, 'light': false}.entries) {
    final dark = theme.value;
    final c = dark ? FincyColors.dark : FincyColors.light;
    group('${theme.key} theme', () {
      test('the linked colour reads on the page and card surfaces', () {
        for (final bg in [c.bg, c.surface, c.surface2]) {
          expect(contrastRatio(c.txn.linked, bg), greaterThanOrEqualTo(4.5));
        }
      });

      testWidgets('clubbed row is in ink and shows the net', (tester) async {
        await _pump(tester, _grouped(), dark: dark);
        expect(_text('Ravi Kumar'), findsOneWidget);
        expect(_text('Linked · 3 payments · 8 Dec 2026'), findsOneWidget);
        expect(_text('−₹100'), findsOneWidget);
        expect(_amountColour(tester, '−₹100'), c.text);
        expect(find.byIcon(Icons.link_rounded), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('a net received shows a plus', (tester) async {
        await _pump(tester, _grouped(direction: Direction.credit), dark: dark);
        expect(_text('+₹100'), findsOneWidget);
      });

      testWidgets('zero net shows Settled', (tester) async {
        await _pump(
          tester,
          _grouped(
            paise: 0,
            direction: Direction.unknown,
            ledgerClass: LedgerClass.grouped,
          ),
          dark: dark,
        );
        expect(_text('Settled · ₹0'), findsOneWidget);
        expect(_text('Linked · 3 payments · 8 Dec 2026'), findsOneWidget);
      });

      testWidgets('a group of unknown size says Linked', (tester) async {
        await _pump(tester, _grouped(), dark: dark, count: null);
        expect(_text('Linked · 8 Dec 2026'), findsOneWidget);
      });

      testWidgets('the Linked? chip shows on a suggested payment', (
        tester,
      ) async {
        await _pump(
          tester,
          _grouped(status: GroupStatus.suggested, role: null),
          dark: dark,
        );
        expect(_text('Linked?'), findsOneWidget);
        expect(find.byKey(const ValueKey('linked-chip')), findsOneWidget);
        // It stays a spend row, counted normally.
        expect(_text('−₹100'), findsOneWidget);
        expect(find.byIcon(Icons.link_rounded), findsOneWidget);
      });

      testWidgets('large text on 320 dp: row and chip do not overflow', (
        tester,
      ) async {
        await _pump(
          tester,
          _grouped(status: GroupStatus.suggested, role: null),
          dark: dark,
          textScale: 2,
          size: smallPhone,
        );
        expect(tester.takeException(), isNull);
        await _pump(
          tester,
          _grouped(),
          dark: dark,
          textScale: 2,
          size: smallPhone,
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('dark brand tile gets a ring', (tester) async {
        await pumpFincy(
          tester,
          Scaffold(
            body: TxnTile(
              entry: entry(counterparty: 'Apple', merchantColor: 0xFF000000),
              bundledLogos: const {},
            ),
          ),
          dark: dark,
        );
        final ring = _tileDecoration(tester).border! as Border;
        expect(ring.top.color, c.line);
      });

      testWidgets('a mid-tone brand tile has no ring', (tester) async {
        await pumpFincy(
          tester,
          Scaffold(
            body: TxnTile(
              entry: entry(counterparty: 'Swiggy', merchantColor: 0xFFFC8019),
              bundledLogos: const {},
            ),
          ),
          dark: dark,
        );
        expect(_tileDecoration(tester).border, isNull);
      });

      testWidgets(
        'a very light brand tile has a ring on the light theme only',
        (tester) async {
          await pumpFincy(
            tester,
            Scaffold(
              body: TxnTile(
                entry: entry(counterparty: 'Snow', merchantColor: 0xFFFAFAFA),
                bundledLogos: const {},
              ),
            ),
            dark: dark,
          );
          expect(_tileDecoration(tester).border == null, dark);
        },
      );
    });
  }

  group('helpers', () {
    test('linkedCounts counts clubbed payments per group', () {
      final counts = linkedCounts([
        _grouped(id: 1),
        _grouped(
          id: 2,
          role: GroupRole.member,
          ledgerClass: LedgerClass.grouped,
        ),
        _grouped(id: 3, groupId: 5, status: GroupStatus.suggested, role: null),
        entry(id: 9),
      ]);
      expect(counts, {4: 2});
    });

    test('withoutClubbedMembers drops members only', () {
      final all = [
        _grouped(id: 1),
        _grouped(
          id: 2,
          role: GroupRole.member,
          ledgerClass: LedgerClass.grouped,
        ),
        _grouped(id: 3, status: GroupStatus.suggested, role: null),
        entry(id: 9),
      ];
      expect(withoutClubbedMembers(all).map((e) => e.id), [1, 3, 9]);
    });

    test('ownEntry reads a member by its own direction', () {
      final out = ownEntry(
        _grouped(role: GroupRole.member, ledgerClass: LedgerClass.grouped),
      );
      expect(out.txnKind, TxnKind.spend);
      expect(out.groupStatus, isNull);
      expect(
        ownEntry(
          _grouped(
            direction: Direction.credit,
            role: GroupRole.member,
            ledgerClass: LedgerClass.grouped,
          ),
        ).txnKind,
        TxnKind.received,
      );
      expect(
        ownEntry(
          _grouped(
            direction: Direction.unknown,
            role: GroupRole.member,
            ledgerClass: LedgerClass.grouped,
          ),
        ).ledgerClass,
        LedgerClass.grouped,
      );
    });

    test('ownEntry keeps the note written on the payment', () {
      expect(ownEntry(entry(note: 'Lunch with Asha')).note, 'Lunch with Asha');
    });

    test('a grouped row with no group still reads as linked', () {
      expect(entry(ledgerClass: LedgerClass.grouped).txnKind, TxnKind.linked);
    });
  });
}
