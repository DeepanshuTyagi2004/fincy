import 'package:fincy/app/providers.dart';
import 'package:fincy/features/linked/linked_group_page.dart';
import 'package:fincy/features/linked/linked_providers.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_fincy.dart';

final _now = DateTime.utc(2026, 12, 9, 6);

LedgerEntry _member(int id, Direction d, int paise, DateTime at) => LedgerEntry(
  id: id,
  amount: Paise(paise),
  direction: d,
  ledgerClass: d == Direction.debit ? LedgerClass.spend : LedgerClass.income,
  occurredAt: at,
  bank: 'HDFC',
  method: PaymentMethod.upi,
  counterparty: 'Ravi Kumar',
  groupId: 7,
  groupStatus: GroupStatus.clubbed,
  groupRole: GroupRole.anchor,
);

final _group = LinkSuggestion(
  id: 7,
  counterparty: 'Ravi Kumar',
  members: [
    _member(1, Direction.debit, 123400, DateTime.utc(2026, 12, 5, 6)),
    _member(2, Direction.credit, 50000, DateTime.utc(2026, 12, 5, 9)),
  ],
  net: const Paise(73400),
  netDirection: Direction.debit,
);

void main() {
  for (final size in [const Size(390, 844), smallPhone]) {
    for (final dark in [false, true]) {
      testWidgets('clubbed member date shows in full at ${size.width} dp '
          '${dark ? 'dark' : 'light'}', (tester) async {
        await pumpFincy(
          tester,
          ProviderScope(
            overrides: [
              nowProvider.overrideWithValue(_now),
              linkedGroupProvider(7).overrideWith((ref) async => _group),
            ],
            child: const LinkedGroupPage(id: 7),
          ),
          dark: dark,
          size: size,
        );
        expect(tester.takeException(), isNull);
        final date = find.byKey(const ValueKey('txn-row-date'));
        expect(date, findsNWidgets(2));
        for (final e in date.evaluate()) {
          final p = e.renderObject! as RenderParagraph;
          expect(p.text.toPlainText(), '5 Dec');
          expect(p.didExceedMaxLines, isFalse);
          // One line, laid out whole inside the screen.
          expect(p.size.height, lessThan(p.text.style!.fontSize! * 2.5));
          final r = tester.getRect(find.byWidget(e.widget));
          expect(r.right, lessThanOrEqualTo(size.width));
        }
        final remove = tester.getSize(
          find.byKey(const ValueKey('link-remove-1')),
        );
        expect(remove.width, greaterThanOrEqualTo(48));
        expect(remove.height, greaterThanOrEqualTo(48));
      });
    }
  }
}
