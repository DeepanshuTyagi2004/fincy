import 'package:fincy/widgets/fincy_check.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/linked/linked_group_page.dart';
import 'package:fincy/features/linked/linked_group_widgets.dart';
import 'package:fincy/features/linked/linked_providers.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';
import '../../support/pump_fincy.dart';

final _now = DateTime.utc(2026, 12, 9, 6);

LedgerEntry _m(
  int id,
  Direction d,
  int paise,
  DateTime at, {
  PaymentMethod method = PaymentMethod.other,
  String bank = 'HDFC',
  Set<Channel> channels = const {Channel.sms},
  GroupStatus? status = GroupStatus.suggested,
}) => LedgerEntry(
  id: id,
  amount: Paise(paise),
  direction: d,
  ledgerClass: d == Direction.debit ? LedgerClass.spend : LedgerClass.income,
  occurredAt: at,
  bank: bank,
  method: method,
  counterparty: 'Aditya Sharma',
  groupId: 7,
  groupStatus: status,
  groupRole: status == GroupStatus.clubbed ? GroupRole.anchor : null,
  channels: channels,
);

/// +500 (UPI), +2,000 (manual), -600 (email), +600 (notification): net +2,500.
LinkSuggestion _group({GroupStatus? status = GroupStatus.suggested}) =>
    LinkSuggestion(
      id: 7,
      counterparty: 'Aditya Sharma',
      members: [
        _m(
          1,
          Direction.credit,
          50000,
          DateTime.utc(2026, 12, 3, 9, 30),
          method: PaymentMethod.upi,
          status: status,
        ),
        _m(
          2,
          Direction.credit,
          200000,
          DateTime.utc(2026, 12, 4, 5, 30),
          bank: manualBank,
          channels: const {},
          status: status,
        ),
        _m(
          3,
          Direction.debit,
          60000,
          DateTime.utc(2026, 12, 5, 7, 30),
          channels: {Channel.email},
          status: status,
        ),
        _m(
          4,
          Direction.credit,
          60000,
          DateTime.utc(2026, 12, 7, 4, 30),
          channels: {Channel.notification},
          status: status,
        ),
      ],
      net: const Paise(250000),
      netDirection: Direction.credit,
    );

Future<void> _pump(
  WidgetTester tester,
  LinkSuggestion g, {
  double textScale = 1,
  bool dark = true,
  Size size = const Size(390, 844),
  EdgeInsets padding = EdgeInsets.zero,
}) => pumpFincy(
  tester,
  ProviderScope(
    overrides: [
      nowProvider.overrideWithValue(_now),
      linkedGroupProvider(7).overrideWith((ref) async => g),
    ],
    child: const LinkedGroupPage(id: 7),
  ),
  textScale: textScale,
  dark: dark,
  size: size,
  padding: padding,
);

Finder _text(String t) => find.text(t, findRichText: true);

Finder _in(String key, String t) =>
    find.descendant(of: find.byKey(ValueKey(key)), matching: _text(t));

Finder _row(int id) => find.byKey(ValueKey('link-member-$id'));

/// Toggles a suggested row through its checkbox; the rest of the row opens
/// the payment (#130).
Future<void> _tapRow(WidgetTester tester, int id) async {
  final check = find.byKey(ValueKey('linked-check-$id'));
  await tester.ensureVisible(check);
  await tester.tap(check);
  await tester.pump();
}

Future<void> _tapKeys(WidgetTester tester, Iterable<int> ids) async {
  for (final id in ids) {
    await _tapRow(tester, id);
  }
}

LinkedSilverButton _club(WidgetTester tester) =>
    tester.widget(find.byKey(const ValueKey('link-club')));

class _Holder extends Notifier<LinkSuggestion> {
  _Holder(this.initial);

  final LinkSuggestion initial;

  @override
  LinkSuggestion build() => initial;

  void set(LinkSuggestion g) => state = g;
}

final _field = find.byKey(const ValueKey('list-search'));
final _none = find.byKey(const ValueKey('list-search-none'));

void main() {
  // Where a label wraps depends on the real letters.
  setUpAll(() async {
    final font = FontLoader('Geist');
    for (final w in ['Light', 'Regular', 'Medium', 'SemiBold', 'Bold']) {
      font.addFont(rootBundle.load('assets/fonts/Geist-$w.ttf'));
    }
    await font.load();
  });

  group('suggested group', () {
    testWidgets('hero, totals, rows and source tags', (tester) async {
      await _pump(tester, _group());
      expect(_text('A'), findsOneWidget);
      expect(_text('Aditya Sharma'), findsOneWidget);
      expect(_in('linked-hero-net', '+₹2,500'), findsOneWidget);
      expect(_text('net received · 4 payments · 3–7 Dec'), findsOneWidget);
      expect(_in('linked-total-received', '₹3,100'), findsOneWidget);
      expect(_in('linked-total-paid', '₹600'), findsOneWidget);
      expect(_text('Payments in this group'), findsOneWidget);
      expect(_text('Received from Aditya Sharma'), findsNWidgets(3));
      expect(_text('Paid to Aditya Sharma'), findsOneWidget);
      expect(_text('Thursday, 3 December · 3:00 pm'), findsOneWidget);
      expect(_text('Monday, 7 December · 10:00 am'), findsOneWidget);
      for (final tag in ['UPI', 'Manual', 'Email', 'Notification']) {
        expect(_text(tag), findsOneWidget);
      }
      expect(_text('Count 4 as one'), findsOneWidget);
      expect(_text('Keep separate'), findsOneWidget);
      expect(find.byType(FincyCheck), findsNWidgets(4));
    });

    testWidgets('an SMS payment is tagged SMS', (tester) async {
      await _pump(
        tester,
        LinkSuggestion(
          id: 7,
          counterparty: 'Aditya Sharma',
          members: [
            _m(1, Direction.credit, 1000, DateTime.utc(2026, 12, 3)),
            _m(2, Direction.debit, 500, DateTime.utc(2026, 12, 3, 5)),
          ],
          net: const Paise(500),
          netDirection: Direction.credit,
        ),
      );
      expect(_text('SMS'), findsNWidgets(2));
      expect(_text('net received · 2 payments · 3 Dec'), findsOneWidget);
    });

    testWidgets('a statement payment is tagged Statement', (tester) async {
      await _pump(
        tester,
        LinkSuggestion(
          id: 7,
          counterparty: 'Aditya Sharma',
          members: [
            _m(
              1,
              Direction.credit,
              1000,
              DateTime.utc(2026, 12, 3),
              channels: const {Channel.statement},
            ),
            _m(2, Direction.debit, 500, DateTime.utc(2026, 12, 3, 5)),
          ],
          net: const Paise(500),
          netDirection: Direction.credit,
        ),
      );
      expect(_text('Statement'), findsOneWidget);
      expect(_text('SMS'), findsOneWidget);
    });

    testWidgets('a statement row an SMS also saw is tagged SMS', (
      tester,
    ) async {
      await _pump(
        tester,
        LinkSuggestion(
          id: 7,
          counterparty: 'Aditya Sharma',
          members: [
            _m(
              1,
              Direction.credit,
              1000,
              DateTime.utc(2026, 12, 3),
              channels: const {Channel.statement, Channel.sms},
            ),
            _m(2, Direction.debit, 500, DateTime.utc(2026, 12, 3, 5)),
          ],
          net: const Paise(500),
          netDirection: Direction.credit,
        ),
      );
      expect(_text('Statement'), findsNothing);
      expect(_text('SMS'), findsNWidgets(2));
    });

    testWidgets('an entry added from a balance gap is tagged Manual', (
      tester,
    ) async {
      await _pump(
        tester,
        LinkSuggestion(
          id: 7,
          counterparty: 'Aditya Sharma',
          members: [
            // Added from a gap: it names the bank, no message stands behind it.
            _m(
              1,
              Direction.credit,
              1000,
              DateTime.utc(2026, 12, 3),
              bank: 'Canara',
              channels: const {},
            ),
            _m(2, Direction.debit, 500, DateTime.utc(2026, 12, 3, 5)),
          ],
          net: const Paise(500),
          netDirection: Direction.credit,
        ),
      );
      expect(_text('Manual'), findsOneWidget);
      expect(_text('SMS'), findsOneWidget);
    });

    testWidgets('unticking a row updates net, totals, caption and button', (
      tester,
    ) async {
      await _pump(tester, _group());
      await _tapRow(tester, 2);
      expect(_in('linked-hero-net', '+₹500'), findsOneWidget);
      expect(_text('net received · 3 payments · 3–7 Dec'), findsOneWidget);
      expect(_in('linked-total-received', '₹1,100'), findsOneWidget);
      expect(_in('linked-total-paid', '₹600'), findsOneWidget);
      expect(_text('Count 3 as one'), findsOneWidget);
      // The unticked row is struck through; the others are not.
      expect(find.byKey(const ValueKey('linked-strike-2')), findsOneWidget);
      expect(find.byKey(const ValueKey('linked-strike-1')), findsNothing);
      expect(
        tester.widget<FincyCheck>(find.byType(FincyCheck).at(1)).value,
        false,
      );
      // Ticking it again restores everything.
      await _tapRow(tester, 2);
      expect(_in('linked-hero-net', '+₹2,500'), findsOneWidget);
      expect(find.byKey(const ValueKey('linked-strike-2')), findsNothing);
    });

    testWidgets('the checkbox is its own 48 dp target and toggles', (
      tester,
    ) async {
      await _pump(tester, _group());
      final size = tester.getSize(find.byType(FincyCheck).first);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
      await tester.tap(find.byKey(const ValueKey('linked-check-1')));
      await tester.pump();
      expect(_text('Count 3 as one'), findsOneWidget);
    });

    testWidgets('a net paid reads paid, equal sides read settled', (
      tester,
    ) async {
      await _pump(tester, _group());
      // Keep +500 and -600 only.
      await _tapKeys(tester, [2, 4]);
      expect(_in('linked-hero-net', '−₹100'), findsOneWidget);
      expect(_text('net paid · 2 payments · 3–7 Dec'), findsOneWidget);
      // Keep -600 and +600 only.
      await _tapKeys(tester, [1, 4, 2]);
      await _tapRow(tester, 2);
      expect(_in('linked-hero-net', 'Settled · ₹0'), findsOneWidget);
      expect(_text('settled · 2 payments · 3–7 Dec'), findsOneWidget);
    });

    testWidgets('under two ticked the bar says Pick 2 or more, disabled', (
      tester,
    ) async {
      await _pump(tester, _group());
      await _tapKeys(tester, [1, 2, 3]);
      expect(_text('Pick 2 or more'), findsOneWidget);
      expect(_text('Count 1 as one'), findsNothing);
      expect(_club(tester).onTap, isNull);
      // A tap does nothing (no engine is wired here).
      await tester.tap(find.byKey(const ValueKey('link-club')));
      await tester.pump();
      expect(tester.takeException(), isNull);
      await _tapRow(tester, 1);
      expect(_text('Count 2 as one'), findsOneWidget);
      expect(_club(tester).onTap, isNotNull);
    });

    testWidgets('Select all and Deselect all', (tester) async {
      await _pump(tester, _group());
      expect(_text('Deselect all'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('linked-select-all')));
      await tester.pump();
      expect(_text('Select all'), findsOneWidget);
      expect(_text('Pick 2 or more'), findsOneWidget);
      expect(_in('linked-total-received', '₹0'), findsOneWidget);
      // One left out: still "Select all".
      await _tapKeys(tester, [1, 2, 3]);
      expect(_text('Select all'), findsOneWidget);
      // Ticking the rows scrolled the button away.
      await tester.ensureVisible(
        find.byKey(const ValueKey('linked-select-all')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('linked-select-all')));
      await tester.pump();
      expect(_text('Deselect all'), findsOneWidget);
      expect(_text('Count 4 as one'), findsOneWidget);
    });

    testWidgets('a refreshed group keeps ticks, a grown one starts ticked', (
      tester,
    ) async {
      final holder = NotifierProvider<_Holder, LinkSuggestion>(
        () => _Holder(_group()),
      );
      await pumpFincy(
        tester,
        ProviderScope(
          overrides: [
            nowProvider.overrideWithValue(_now),
            linkedGroupProvider(
              7,
            ).overrideWith((ref) async => ref.watch(holder)),
          ],
          child: const LinkedGroupPage(id: 7),
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(LinkedGroupPage)),
      );
      Future<void> update(LinkSuggestion g) async {
        container.read(holder.notifier).set(g);
        await tester.pump();
        await tester.pump();
      }

      await _tapRow(tester, 1);
      expect(_text('Count 3 as one'), findsOneWidget);
      // The same payments again: the tick stays off.
      await update(_group());
      expect(_text('Count 3 as one'), findsOneWidget);
      // One more payment arrives: everything starts ticked.
      final g = _group();
      await update(
        LinkSuggestion(
          id: 7,
          counterparty: g.counterparty,
          members: [
            ...g.members,
            _m(5, Direction.credit, 100, DateTime.utc(2026, 12, 8)),
          ],
          net: const Paise(250100),
          netDirection: Direction.credit,
        ),
      );
      expect(_text('Count 5 as one'), findsOneWidget);
    });

    for (final dark in [true, false]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('320 dp at text ${scale}x, dark $dark: no overflow', (
          tester,
        ) async {
          await _pump(
            tester,
            _group(),
            dark: dark,
            textScale: scale,
            size: smallPhone,
          );
          await _tapRow(tester, 3);
          expect(tester.takeException(), isNull);
          await _tapKeys(tester, [1, 2, 4]);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  group('bottom bar and header layout', () {
    final keep = find.byKey(const ValueKey('link-keep'));
    final club = find.byKey(const ValueKey('link-club'));

    testWidgets('the bar clears the bottom inset; buttons side by side', (
      tester,
    ) async {
      await _pump(tester, _group(), padding: const EdgeInsets.only(bottom: 34));
      final screen = tester.view.physicalSize.height;
      expect(tester.getBottomLeft(keep).dy, lessThanOrEqualTo(screen - 34));
      expect(tester.getBottomLeft(club).dy, lessThanOrEqualTo(screen - 34));
      final k = tester.getRect(keep);
      final c = tester.getRect(club);
      expect(k.height, c.height);
      expect(k.height, greaterThanOrEqualTo(48));
      expect(k.top, c.top);
      expect(k.right + 12, c.left);
      expect(c.width, k.width);
    });

    testWidgets('disabled Club keeps the layout', (tester) async {
      await _pump(tester, _group());
      final before = tester.getRect(club);
      await _tapKeys(tester, [1, 2, 3]);
      expect(_text('Pick 2 or more'), findsOneWidget);
      expect(tester.getRect(club), before);
    });

    testWidgets('Select all ends where the cards end', (tester) async {
      await _pump(tester, _group());
      final all = tester.getRect(
        find.byKey(const ValueKey('linked-select-all')),
      );
      expect(all.right, tester.getRect(_row(1)).right);
      expect(all.height, greaterThanOrEqualTo(48));
      expect(
        all.left,
        greaterThan(tester.getRect(_text('Payments in this group')).right),
      );
    });

    testWidgets('the last row and the note end above the bar', (tester) async {
      await _pump(tester, _group(), size: smallPhone);
      final scroll = find.byType(SingleChildScrollView);
      await tester.drag(scroll, const Offset(0, -2000));
      await tester.pumpAndSettle();
      final bar = tester.getRect(find.byType(LinkedBottomBar));
      expect(
        tester.getRect(_text('Counted on their own until you decide.')).bottom,
        lessThanOrEqualTo(bar.top),
      );
      expect(tester.getRect(_row(4)).bottom, lessThanOrEqualTo(bar.top));
    });

    testWidgets('rhythm: totals, header and rows', (tester) async {
      await _pump(tester, _group());
      final totals = tester.getRect(find.byType(LinkedTotals));
      final title = tester.getRect(_text('Payments in this group'));
      expect(title.top - totals.bottom, greaterThanOrEqualTo(24));
      final rows = [for (var i = 1; i <= 4; i++) tester.getRect(_row(i))];
      for (var i = 1; i < 4; i++) {
        expect(rows[i].top - rows[i - 1].bottom, 8);
      }
    });

    for (final scale in [1.0, 1.4, 2.0]) {
      testWidgets('320 dp, ${scale}x: bar buttons equal height, no overflow', (
        tester,
      ) async {
        await _pump(
          tester,
          _group(),
          textScale: scale,
          size: smallPhone,
          padding: const EdgeInsets.only(bottom: 34),
        );
        expect(tester.takeException(), isNull);
        expect(tester.getSize(keep).height, tester.getSize(club).height);
        expect(tester.getSize(club).height, greaterThanOrEqualTo(48));
      });
    }

    testWidgets('clubbed bar: Add over Unclub, full width, above the inset', (
      tester,
    ) async {
      await _pump(
        tester,
        _group(status: GroupStatus.clubbed),
        padding: const EdgeInsets.only(bottom: 34),
      );
      final u = tester.getRect(find.byKey(const ValueKey('link-unclub')));
      final a = tester.getRect(find.byKey(const ValueKey('link-add')));
      expect(u.width, a.width);
      expect(a.height, greaterThanOrEqualTo(48));
      expect(u.height, greaterThanOrEqualTo(48));
      expect(a.bottom, lessThanOrEqualTo(u.top));
      expect(u.bottom, lessThanOrEqualTo(tester.view.physicalSize.height - 34));
    });
  });

  group('clubbed and separate groups', () {
    testWidgets('nothing ticked states no net', (tester) async {
      await _pump(tester, _group());
      await tester.tap(find.byKey(const ValueKey('linked-select-all')));
      // The net closes over a few frames.
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('linked-hero-net')), findsNothing);
      expect(_text('No payments ticked'), findsOneWidget);
    });

    testWidgets('a kept-separate group says so', (tester) async {
      await _pump(tester, _group(status: null));
      expect(
        _text('Kept separate. Each payment counts on its own.'),
        findsOneWidget,
      );
    });

    testWidgets('a failed candidate read says so', (tester) async {
      await pumpFincy(
        tester,
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            nowProvider.overrideWithValue(_now),
            linkedGroupProvider(
              7,
            ).overrideWith((ref) async => _group(status: GroupStatus.clubbed)),
            groupCandidatesProvider(
              7,
            ).overrideWith((ref) async => throw StateError('read')),
          ],
          child: const LinkedGroupPage(id: 7),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('link-add')));
      await tester.pumpAndSettle();
      expect(
        _text('Something went wrong reading the data on this phone.'),
        findsOneWidget,
      );
    });

    testWidgets('clubbed: no ticks; Unclub, Add and remove stay', (
      tester,
    ) async {
      await _pump(tester, _group(status: GroupStatus.clubbed));
      expect(find.byType(FincyCheck), findsNothing);
      expect(find.byKey(const ValueKey('link-club')), findsNothing);
      expect(find.byKey(const ValueKey('link-unclub')), findsOneWidget);
      expect(find.byKey(const ValueKey('link-add')), findsOneWidget);
      expect(_in('linked-hero-net', '+₹2,500'), findsOneWidget);
      expect(find.byType(LinkedPaymentRow), findsNWidgets(4));
      expect(_text('Counted once, as the net.'), findsOneWidget);
      // The ways out live in the sheet.
      await tester.tap(find.byKey(const ValueKey('link-add')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('link-remove-1')), findsOneWidget);
      final remove = tester.getSize(
        find.byKey(const ValueKey('link-remove-1')),
      );
      expect(remove.width, greaterThanOrEqualTo(48));
      expect(remove.height, greaterThanOrEqualTo(48));
    });

    testWidgets('a screen reader can take a payment out of a club', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, _group(status: GroupStatus.clubbed));
      await tester.tap(find.byKey(const ValueKey('link-add')));
      await tester.pumpAndSettle();
      tester.semantics.performAction(
        find.semantics.byLabel('Remove from group').first,
        SemanticsAction.tap,
      );
      await tester.pumpAndSettle();
      // The sheet closed with the choice.
      expect(find.byKey(const ValueKey('link-remove-1')), findsNothing);
      semantics.dispose();
    });

    testWidgets('separate: rows only, no bar', (tester) async {
      await _pump(tester, _group(status: null));
      expect(find.byType(LinkedPaymentRow), findsNWidgets(4));
      expect(find.byType(FincyCheck), findsNothing);
      expect(find.byType(LinkedBottomBar), findsNothing);
      expect(find.byKey(const ValueKey('link-unclub')), findsNothing);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('clubbed at 320 dp, text ${scale}x: no overflow', (
        tester,
      ) async {
        await _pump(
          tester,
          _group(status: GroupStatus.clubbed),
          textScale: scale,
          dark: false,
          size: smallPhone,
        );
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('helpers', () {
    test('linkedDateRange', () {
      LedgerEntry at(DateTime d) => _m(1, Direction.debit, 100, d);
      String range(DateTime a, DateTime b) =>
          linkedDateRange([at(a), at(b)], 'en', thisYear: 2026);
      expect(
        range(DateTime.utc(2026, 12, 5), DateTime.utc(2026, 12, 5, 3)),
        '5 Dec',
      );
      expect(
        range(DateTime.utc(2026, 12, 3), DateTime.utc(2026, 12, 7)),
        '3–7 Dec',
      );
      expect(
        range(DateTime.utc(2026, 11, 28), DateTime.utc(2026, 12, 2)),
        '28 Nov – 2 Dec',
      );
      expect(
        range(DateTime.utc(2025, 12, 3), DateTime.utc(2025, 12, 7)),
        '3–7 Dec 2025',
      );
      expect(
        range(DateTime.utc(2025, 11, 28), DateTime.utc(2025, 12, 2)),
        '28 Nov – 2 Dec 2025',
      );
      expect(
        range(DateTime.utc(2025, 12, 28), DateTime.utc(2026, 1, 2)),
        '28 Dec 2025 – 2 Jan 2026',
      );
    });
  });

  for (final count in [7, 8]) {
    testWidgets('$count payments to add: a search field from 8 on', (
      tester,
    ) async {
      await pumpFincy(
        tester,
        ProviderScope(
          overrides: [
            nowProvider.overrideWithValue(_now),
            linkedGroupProvider(
              7,
            ).overrideWith((ref) async => _group(status: GroupStatus.clubbed)),
            groupCandidatesProvider(7).overrideWith(
              (ref) async => [
                for (var i = 1; i <= count; i++)
                  entry(id: 100 + i, paise: i * 100),
              ],
            ),
          ],
          child: const LinkedGroupPage(id: 7),
        ),
        size: const Size(390, 2000),
      );
      await tester.tap(find.byKey(const ValueKey('link-add')));
      await tester.pumpAndSettle();
      if (count < 8) {
        expect(_field, findsNothing);
        return;
      }
      await tester.enterText(_field, '₹3');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('link-candidate-103')), findsOneWidget);
      expect(find.byKey(const ValueKey('link-candidate-104')), findsNothing);
      await tester.enterText(_field, 'zzzz');
      await tester.pumpAndSettle();
      expect(_none, findsOneWidget);
    });
  }
}
