import 'package:fincy/features/splits/person_grid.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/splits/contact_picker.dart';
import 'package:fincy/features/splits/split_drawer.dart';
import 'package:fincy/features/splits/split_form.dart';
import 'package:fincy/features/splits/split_payment_step.dart';
import 'package:fincy_engine/fincy_engine.dart'
    show Direction, FincyEngine, LedgerClass, LedgerEntry, Paise, TransferKind;
import 'package:fincy/features/transaction/transaction_page.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/widgets/fincy_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/amount_field.dart';
import '../../support/entries.dart';
import '../../support/fake_api.dart';
import '../../support/pump_fincy.dart';
import '../../support/shell_harness.dart';
import '../../support/split_steps.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

const _post = '/v1/splits';
final _clock = DateTime.utc(2026, 12, 12, 6);

/// The split the server answers: the user paid [paise], half each with Rohan.
Map<String, Object?> _saved(int paise) => {
  'id': 'e-new',
  'groupId': null,
  'paise': paise,
  'note': null,
  'payerUserId': meId,
  'createdBy': meId,
  'updatedBy': null,
  'occurredOn': '2026-12-08',
  'createdAt': '2026-12-12T10:00:00.000Z',
  'deleted': false,
  'deletedBy': null,
  'shares': [
    {'userId': meId, 'paise': paise ~/ 2},
    {'userId': rohanId, 'paise': paise - paise ~/ 2},
  ],
  'fileIds': <Object?>[],
};

FakeApi _api() => splitsApi()
  ..on('POST', _post, (_) => FakeReply(201, _saved(149900)))
  ..on(
    'POST',
    '/v1/splits/ticket',
    (_) => const FakeReply(200, {'ticket': 't'}),
  );

BuildContext _context(WidgetTester tester) =>
    tester.element(find.byType(Scaffold).first);

FincyEngine _engine(WidgetTester tester) =>
    ProviderScope.containerOf(_context(tester)).read(engineProvider);

Future<void> _tap(WidgetTester tester, Finder finder) =>
    tapPastPad(tester, finder);

Finder _row(int id) => find.byKey(ValueKey('split-pay-row-$id'));

Finder _search() => find.byKey(const ValueKey('split-pay-search'));

/// The ids of the payment rows showing, top to bottom.
List<int> _rows(WidgetTester tester) {
  final ids = <int, double>{};
  for (final w in tester.widgetList<FincyButton>(find.byType(FincyButton))) {
    final key = w.key;
    if (key is ValueKey<String> && key.value.startsWith('split-pay-row-')) {
      final id = int.parse(key.value.substring('split-pay-row-'.length));
      ids[id] = tester.getTopLeft(_row(id)).dy;
    }
  }
  return (ids.entries.toList()..sort((a, b) => a.value.compareTo(b.value)))
      .map((e) => e.key)
      .toList();
}

Future<void> _open(
  WidgetTester tester, {
  FakeApi? api,
  Size size = const Size(390, 844),
  double textScale = 1,
}) => openSplits(
  tester,
  api ?? _api(),
  clock: () => _clock,
  messages: sampleMessages,
  size: size,
  textScale: textScale,
);

Future<void> _drawer(
  WidgetTester tester, [
  SplitNewArgs args = const SplitNewArgs(),
]) async {
  showSplitDrawer(_context(tester), args);
  await tester.pumpAndSettle();
}

Future<void> _fill(WidgetTester tester, String label, String text) async {
  if (label == 'Amount (₹)') return typeAmount(tester, text);
  await tester.enterText(find.widgetWithText(TextField, label), text);
  await tester.pumpAndSettle();
}

/// Awaits an engine write with frames pumped between real-time waits: a write
/// re-reads the ledger through streams only the frame loop drives.
Future<void> _write(WidgetTester tester, Future<void> write) async {
  var done = false;
  final pending = write.whenComplete(() => done = true);
  while (!done) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  await pending;
}

Map<String, Object?> _body(FakeApi api) =>
    api.requests.singleWhere((r) => r.method == 'POST' && r.path == _post).body!
        as Map<String, Object?>;

/// The group to pick, by name (the picked one also shows on its own card).
Finder _group(String name) => find.ancestor(
  of: find.text(name),
  matching: find.byWidgetPredicate(
    (w) => w is FincyCard && '${w.key}'.contains('split-group-'),
  ),
);

void main() {
  group('splittablePayments', () {
    List<int> ids(List<LedgerEntry> l) => [for (final e in l) e.id];

    test('keeps spending debits, newest first', () {
      final list = splittablePayments([
        entry(id: 1, at: DateTime.utc(2026, 12, 1)),
        entry(id: 2, at: DateTime.utc(2026, 12, 10)),
        entry(id: 3, at: DateTime.utc(2026, 12, 5)),
      ]);
      expect(ids(list), [2, 3, 1]);
    });

    test('drops credits, transfers, excluded and split payments', () {
      final at = DateTime.utc(2026, 12, 10);
      final list = splittablePayments([
        entry(id: 1, at: at),
        entry(id: 2, at: at, direction: Direction.credit),
        entry(
          id: 3,
          at: at,
          ledgerClass: LedgerClass.transfer,
          transfer: TransferKind.cardBill,
        ),
        entry(id: 4, at: at, excluded: true),
        entry(id: 5, at: at, splitId: 's1', myShare: 100),
        entry(id: 7, at: at, ledgerClass: LedgerClass.needsReview),
      ]);
      expect(ids(list), [1]);
    });

    test('a payment of any age is there', () {
      final list = splittablePayments([
        entry(id: 1, at: DateTime.utc(2026, 11, 12)),
        entry(id: 2, at: DateTime.utc(2023, 1, 2)),
      ]);
      expect(ids(list), [1, 2]);
    });
  });

  group('a long list', () {
    // One payment a day, the newest on 11 December.
    final payments = [
      for (var i = 0; i < 100; i++)
        entry(id: i, at: DateTime.utc(2026, 12, 11 - i, 6)),
    ];

    Future<void> list(WidgetTester tester) => pumpFincy(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: SplitPaymentStep(
            payments: payments,
            selectedTxnId: null,
            onPick: (_) {},
            manual: false,
            onManual: (_) {},
            amountField: const SizedBox(),
            noteField: const SizedBox(),
            today: DateTime(2026, 12, 12),
          ),
        ),
      ),
    );

    testWidgets('grows as it is scrolled, down to the oldest payment', (
      tester,
    ) async {
      await list(tester);
      expect(_rows(tester), hasLength(splitPaymentPage));
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      for (var i = 0; i < 10; i++) {
        position.jumpTo(position.maxScrollExtent);
        await tester.pump();
      }
      expect(_rows(tester), hasLength(payments.length));
      expect(_rows(tester).last, 99);
    });

    testWidgets('dates narrow it, and the chip clears them', (tester) async {
      await list(tester);
      await tester.tap(find.byKey(const ValueKey('split-pay-dates')));
      await tester.pumpAndSettle();
      for (final key in [
        'date-prev',
        'date-day-3',
        'date-day-5',
        'date-done',
      ]) {
        await tester.ensureVisible(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
      }
      // 5, 4 and 3 November.
      expect(_rows(tester), [36, 37, 38]);
      expect(find.text('3 Nov – 5 Nov'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('split-pay-dates-clear')));
      await tester.pumpAndSettle();
      expect(_rows(tester), hasLength(splitPaymentPage));
    });

    testWidgets('one day is named once', (tester) async {
      await list(tester);
      await tester.tap(find.byKey(const ValueKey('split-pay-dates')));
      await tester.pumpAndSettle();
      for (final key in [
        'date-prev',
        'date-day-3',
        'date-day-3',
        'date-done',
      ]) {
        await tester.ensureVisible(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
      }
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('split-pay-dates-clear')),
          matching: find.text('3 Nov'),
        ),
        findsOneWidget,
      );
      expect(_rows(tester), [38]);
    });
  });

  group('payment step', () {
    shellTest('opens first, with the four steps and recent debits newest '
        'first', (tester) async {
      await _open(tester);
      await _drawer(tester);
      for (final s in ['payment', 'who', 'how', 'details']) {
        expect(splitStep(s), findsOneWidget);
      }
      // Amazon 12-08 (3), Chai Point 12-07 (2), Swiggy 12-06 (1), Bigbasket
      // 12-05 (5); the credit (4) is not offered.
      expect(_rows(tester), [3, 2, 1, 5]);
      expect(_row(4), findsNothing);
      expect(find.text('Split the bill'), findsOneWidget);
      expect(find.text('Next'), findsNothing);
      // No way past it except a pick or an amount.
      await tester.tap(splitStep('who'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('Pick a payment'), findsOneWidget);
    });

    shellTest('a payment already split is left out', (tester) async {
      await _open(tester);
      await _write(
        tester,
        _engine(
          tester,
        ).setSplitShare(3, splitId: 's-old', myShare: const Paise(100)),
      );
      await _drawer(tester);
      expect(_rows(tester), [2, 1, 5]);
    });

    shellTest('search filters by payee', (tester) async {
      await _open(tester);
      await _drawer(tester);
      await tester.enterText(_search(), 'chai');
      await tester.pumpAndSettle();
      expect(_rows(tester), [2]);
      await tester.enterText(_search(), 'zzz');
      await tester.pumpAndSettle();
      expect(_rows(tester), isEmpty);
      expect(find.text('No match'), findsOneWidget);
      await tester.enterText(_search(), '');
      await tester.pumpAndSettle();
      expect(_rows(tester), hasLength(4));
    });

    shellTest('picking a payment sets the amount, then the split links the '
        'payment', (tester) async {
      final api = _api();
      await _open(tester, api: api);
      await _drawer(tester);
      await _tap(tester, _row(3));

      // On Who now, the header names the payment and its amount.
      expect(find.text('Pick a payment'), findsNothing);
      expect(find.textContaining('₹1,499'), findsWidgets);
      final form = tester.widget<SplitForm>(find.byType(SplitForm));
      expect(form.args.txnId, isNull);
      await _tap(tester, find.widgetWithText(PersonGridTile, 'Rohan Mehta'));
      await splitNext(tester);
      await splitHowDone(tester);
      // Dated the payment's day (IST).
      expect(find.text('8 Dec'), findsOneWidget);
      await _tap(tester, find.text('Save split'));

      final body = _body(api);
      expect(body['paise'], 149900);
      expect(body['occurredOn'], '2026-12-08');
      expect(body['note'], isNotEmpty);
      // The share is linked to that payment: its amount now counts my half.
      final entry = (await tester.runAsync(
        () => _engine(tester).watchLedger().first,
      ))!.firstWhere((e) => e.id == 3);
      expect(entry.splitId, 'e-new');
      expect(entry.myShare, const Paise(74950));
      expect(entry.paidAmount, const Paise(149900));
    });

    shellTest('the row and the header open the payment', (tester) async {
      await _open(tester);
      await _drawer(tester);
      await _tap(tester, find.byKey(const ValueKey('split-pay-open-3')));
      expect(find.byType(TransactionPage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _tap(tester, _row(3));
      await _tap(tester, find.byKey(const ValueKey('split-open-payment')));
      expect(find.byType(TransactionPage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      // The split is still there to finish.
      expect(find.byType(SplitForm), findsOneWidget);
    });

    shellTest('the title row and the steps share the same edges', (
      tester,
    ) async {
      await _open(tester);
      await _drawer(tester);
      await _tap(tester, _row(3));
      double left(Finder f) => tester.getTopLeft(f).dx;
      final back = find.descendant(
        of: find.byKey(const ValueKey('split-step-back')),
        matching: find.byType(Icon),
      );
      final close = find.descendant(
        of: find.byKey(const ValueKey('split-close')),
        matching: find.byType(Icon),
      );
      final first = splitStep('payment');
      expect(left(back), left(first));
      expect(
        tester.getTopRight(close).dx,
        tester.getTopRight(splitStep('details')).dx,
      );
      // Every name starts where its part of the line starts.
      for (final s in ['payment', 'who', 'how', 'details']) {
        final name = find.descendant(
          of: splitStep(s),
          matching: find.byType(Text),
        );
        expect(left(name), left(splitStep(s)));
      }
    });

    shellTest(
      'Choose from contacts opens the phone list and picks the person',
      (tester) async {
        await openSplits(
          tester,
          _api()..on(
            'POST',
            '/v1/people/lookup',
            (_) => const FakeReply(200, {'onFincy': false}),
          ),
          clock: () => _clock,
          messages: sampleMessages,
          overrides: [
            contactPickerProvider.overrideWithValue(
              () async => const PickedContact(
                name: 'Kabir Shah',
                numbers: ['+91 98111 11111'],
              ),
            ),
          ],
        );
        await _drawer(tester, const SplitNewArgs(paise: 120000));
        // The people added before are one row, over the way to the contacts.
        final row = find.byKey(const ValueKey('split-people-row'));
        final contacts = find.byKey(const ValueKey('split-contacts'));
        final rohan = find.widgetWithText(PersonGridTile, 'Rohan Mehta');
        expect(find.descendant(of: row, matching: rohan), findsOneWidget);
        expect(
          tester.getBottomLeft(row).dy,
          lessThanOrEqualTo(tester.getTopLeft(contacts).dy),
        );
        await _tap(tester, contacts);
        expect(find.text('Invite to Fincy'), findsOneWidget);
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
        final chip = find.widgetWithText(PersonGridTile, 'Kabir Shah');
        expect(tester.widget<PersonGridTile>(chip).selected, isTrue);
      },
    );

    shellTest('going back to Payment lets another be picked', (tester) async {
      final api = _api();
      await _open(tester, api: api);
      await _drawer(tester);
      await _tap(tester, _row(3));
      await _tap(tester, find.byKey(const ValueKey('split-step-back')));
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      await _tap(tester, _row(2));
      await _tap(tester, find.widgetWithText(PersonGridTile, 'Rohan Mehta'));
      await _details(tester);
      await _tap(tester, find.text('Save split'));
      expect(_body(api)['paise'], 12000);
      expect(_body(api)['occurredOn'], '2026-12-07');
    });

    shellTest('an amount by hand needs an amount, then saves unlinked', (
      tester,
    ) async {
      final api = _api();
      await _open(tester, api: api);
      await _drawer(tester);
      await _tap(tester, find.byKey(const ValueKey('split-pay-mode-1')));
      expect(_row(3), findsNothing);
      await _tap(tester, find.text('Next'));
      expect(find.text('Enter the bill amount first.'), findsOneWidget);
      await _fill(tester, 'Amount (₹)', '250.50');
      await _fill(tester, 'What was it for?', 'Auto fare');
      await _tap(tester, find.text('Next'));
      expect(find.text('Split ₹250.50'), findsOneWidget);
      await _tap(tester, find.widgetWithText(PersonGridTile, 'Rohan Mehta'));
      await splitNext(tester);
      await splitHowDone(tester);
      expect(find.text('Today'), findsOneWidget);
      await _tap(tester, find.text('Save split'));

      final body = _body(api);
      expect(body['paise'], 25050);
      expect(body['note'], 'Auto fare');
      expect(body['occurredOn'], '2026-12-12');
      final ledger = (await tester.runAsync(
        () => _engine(tester).watchLedger().first,
      ))!;
      expect(ledger.every((e) => e.splitId == null), isTrue);
    });

    shellTest('the list comes back from an amount by hand, dropping it', (
      tester,
    ) async {
      await _open(tester);
      await _drawer(tester);
      await _tap(tester, find.byKey(const ValueKey('split-pay-mode-1')));
      await _fill(tester, 'Amount (₹)', '90');
      await _tap(tester, find.byKey(const ValueKey('split-pay-mode-0')));
      expect(_rows(tester), hasLength(4));
      await _tap(tester, find.byKey(const ValueKey('split-pay-mode-1')));
      expect(
        tester
            .widget<TextField>(find.widgetWithText(TextField, 'Amount (₹)'))
            .controller!
            .text,
        isEmpty,
      );
    });

    shellTest('the payment or amount choice sits above the search field', (
      tester,
    ) async {
      await _open(tester);
      await _drawer(tester);
      final modeTop = tester.getTopLeft(
        find.byKey(const ValueKey('split-pay-mode-1')),
      );
      expect(modeTop.dy, lessThan(tester.getTopLeft(_search()).dy));
    });

    shellTest('no recent payment says so and offers the amount', (
      tester,
    ) async {
      await openSplits(tester, _api(), clock: () => _clock);
      await _drawer(tester);
      expect(find.text('No payments to split.'), findsOneWidget);
      expect(find.byKey(const ValueKey('split-pay-mode-1')), findsOneWidget);
    });

    shellTest('a drawer opened with a payment skips the step', (tester) async {
      await _open(tester);
      await _drawer(tester, const SplitNewArgs(paise: 120000));
      expect(splitStep('payment'), findsNothing);
      expect(splitStep('who'), findsOneWidget);
      expect(find.text('Pick a payment'), findsNothing);
    });

    shellTest('a group started drawer shows the group on Who after the pick', (
      tester,
    ) async {
      await _open(tester);
      await _drawer(tester, const SplitNewArgs(groupId: flatId));
      expect(splitStep('payment'), findsOneWidget);
      await _tap(tester, _row(2));
      expect(tester.widget<FincyCard>(_group('Flat 302')).selected, isTrue);
      expect(
        find.widgetWithText(PersonGridTile, 'Rohan Mehta'),
        findsOneWidget,
      );
    });

    shellTest('fits 320 dp at 200% text', (tester) async {
      await _open(tester, size: const Size(320, 568), textScale: 2);
      await _drawer(tester);
      expect(tester.takeException(), isNull);
      await _tap(tester, find.byKey(const ValueKey('split-pay-mode-1')));
      expect(tester.takeException(), isNull);
    });
  });
}

/// Who → Details when the drawer is still on Who.
Future<void> _details(WidgetTester tester) async {
  if (splitNextButton().evaluate().isNotEmpty) await splitToDetails(tester);
}
