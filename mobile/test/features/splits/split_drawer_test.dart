import 'dart:async';

import 'package:fincy/features/splits/person_grid.dart';
import 'package:fincy/app/format.dart';
import 'package:fincy/app/local_data.dart' show dataOwnerKeyName;
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/splits/split_drawer.dart';
import 'package:fincy/features/splits/split_form.dart';
import 'package:fincy/features/splits/split_how.dart' show SplitHow;
import 'package:fincy/features/splits/split_link.dart';
import 'package:fincy/features/splits/split_snapshot.dart';
import 'package:fincy/features/splits/splits_models.dart';
import 'package:fincy/features/splits/splits_repository.dart';
import 'package:fincy/widgets/fincy_bottom_sheet.dart';
import 'package:fincy_engine/fincy_engine.dart'
    show FincyEngine, LedgerEntry, Paise;
import 'package:fincy/widgets/fincy_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/shoot.dart';
import '../../support/split_pad.dart';
import '../../support/amount_field.dart';
import '../../support/fake_api.dart';
import '../../support/memory_key_store.dart';
import '../../support/shell_harness.dart';
import '../../support/split_steps.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

const _post = '/v1/splits';
const _ticket = '/v1/splits/ticket';
const _patch = '/v1/splits/e-new';
final _clock = DateTime.utc(2026, 12, 12, 6);

/// A split as the server answers it.
Map<String, Object?> _saved({
  required int paise,
  String payer = meId,
  required Map<String, int> shares,
  String? groupId,
}) => {
  'id': 'e-new',
  'groupId': groupId,
  'paise': paise,
  'note': null,
  'payerUserId': payer,
  'createdBy': meId,
  'updatedBy': null,
  'occurredOn': '2026-12-08',
  'createdAt': '2026-12-12T10:00:00.000Z',
  'deleted': false,
  'deletedBy': null,
  'shares': [
    for (final e in shares.entries) {'userId': e.key, 'paise': e.value},
  ],
  'fileIds': <Object?>[],
};

FakeApi _api({Object? reply, FakeApi? base}) {
  final api = base ?? splitsApi();
  api
    ..on(
      'POST',
      _post,
      (_) => reply == null ? splitSaved : FakeReply(201, reply),
    )
    ..on('POST', _ticket, (_) => const FakeReply(200, {'ticket': 'tk-1'}))
    ..on('DELETE', _patch, (_) => const FakeReply(204, null));
  if (reply != null) api.on('PATCH', _patch, (_) => FakeReply(200, reply));
  return api;
}

BuildContext _context(WidgetTester tester) =>
    tester.element(find.byType(Scaffold).first);

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(_context(tester));

FincyEngine _engine(WidgetTester tester) =>
    _container(tester).read(engineProvider);

Future<void> _tap(WidgetTester tester, Finder finder) =>
    tapPastPad(tester, finder);

/// Who → Details when the drawer is still on Who (an edit starts on Details).
Future<void> _details(WidgetTester tester) async {
  if (splitNextButton().evaluate().isNotEmpty) await splitToDetails(tester);
}

/// The group to pick, by name (the picked one also shows on its own card).
Finder _group(String name) => find.ancestor(
  of: find.text(name),
  matching: find.byWidgetPredicate(
    (w) => w is FincyCard && '${w.key}'.contains('split-group-'),
  ),
);

Finder _chip(String name) => find.widgetWithText(PersonGridTile, name);

List<SeenRequest> _sent(FakeApi api, String method, String path) =>
    api.requests.where((r) => r.method == method && r.path == path).toList();

Map<String, Object?> _body(FakeApi api, String method, String path) =>
    _sent(api, method, path).single.body! as Map<String, Object?>;

/// Opens the Splits tab on a ledger with one payment, and returns it.
Future<LedgerEntry> _open(
  WidgetTester tester,
  FakeApi api, {
  MemoryKeyStore? keys,
  List<String> messages = const ['icici_upi_debit'],
}) async {
  await openSplits(
    tester,
    api,
    keys: keys,
    cancelContacts: true,
    clock: () => _clock,
    messages: [
      for (final m in messages)
        fixtureSms(m, receivedAt: DateTime.utc(2026, 12, 8)),
    ],
  );
  return (await tester.runAsync(
    () => _engine(tester).watchLedger().first,
  ))!.single;
}

Future<void> _drawer(
  WidgetTester tester, {
  SplitNewArgs args = const SplitNewArgs(paise: 120000),
  Expense? editing,
}) async {
  showSplitDrawer(_context(tester), args, editing: editing);
  await tester.pumpAndSettle();
}

/// Awaits an engine write the way the app does: with frames pumped between
/// real-time waits, because a write re-reads the ledger through streams that
/// only the frame loop drives.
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

Future<LedgerEntry> _entry(WidgetTester tester, int id) async =>
    (await tester.runAsync(
      () => _engine(tester).watchLedger().first,
    ))!.firstWhere((e) => e.id == id);

/// The payment's drawer, opened from its page with Split this.
Future<void> _splitFromTxnPage(WidgetTester tester, int id) async {
  GoRouter.of(_context(tester)).push('/txn/$id');
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('txn-split')));
  await tester.pumpAndSettle();
}

void main() {
  group('split drawer', () {
    shellTest('drawer opens from transaction page Split this with amount and '
        'payment date', (tester) async {
      final entry = await _open(tester, _api());
      await _splitFromTxnPage(tester, entry.id);

      final form = tester.widget<SplitForm>(find.byType(SplitForm));
      expect(form.host, SplitFormHost.sheet);
      expect(form.args.paise, entry.amount.value);
      expect(form.args.txnId, entry.id);
      expect(form.args.occurredOn, istDay(entry.occurredAt));
      expect(find.byType(FincyBottomSheet), findsOneWidget);
      // The date row is on Details: pick a person and go there.
      await _tap(tester, _chip('Rohan Mehta'));
      await _details(tester);
      // 8 Dec, four days before the test clock: shown as a date.
      expect(find.text('8 Dec'), findsOneWidget);
    });

    shellTest('two people shows four quick choices; tapping "Rohan Mehta is '
        'owed the full amount" sets payer Rohan and my share = total', (
      tester,
    ) async {
      final api = _api();
      await _open(tester, api);
      await _drawer(tester);
      await _tap(tester, _chip('Rohan Mehta'));
      await splitNext(tester);
      for (final key in ['you-paid', 'you-owed', 'they-paid', 'they-owed']) {
        expect(find.byKey(ValueKey('split-how-quick-$key')), findsOneWidget);
      }
      await _tap(tester, find.text('Rohan Mehta is owed the full amount'));
      expect(
        find.text('Paid by Rohan Mehta · by exact amounts'),
        findsOneWidget,
      );

      await _details(tester);
      await _tap(tester, find.text('Save split'));
      final body = _body(api, 'POST', _post);
      expect(body['payerUserId'], rohanId);
      expect(body['shares'], [
        {'userId': meId, 'paise': 120000},
      ]);
    });

    shellTest('Go unlimited in the drawer closes it and opens the paywall', (
      tester,
    ) async {
      final api = _api()
        ..on(
          'POST',
          _post,
          (_) => const FakeReply(402, {'error': 'split_limit'}),
        );
      await _open(tester, api);
      await _drawer(tester);
      await _tap(tester, _chip('Rohan Mehta'));
      await _details(tester);
      await _tap(tester, find.text('Save split'));
      expect(find.text("You've used all 5 splits today"), findsOneWidget);
      await tester.tap(find.text('See Premium'));
      await tester.pumpAndSettle();
      expect(find.byType(SplitForm), findsNothing);
      expect(find.byType(FincyBottomSheet), findsNothing);
      expect(GoRouter.of(_context(tester)).state.uri.path, '/paywall');
    });

    shellTest('three people shows no quick choices', (tester) async {
      await _open(tester, _api());
      await _drawer(tester);
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, _chip('Priya Nair'));
      await splitNext(tester);
      expect(find.text('More ways'), findsNothing);
      expect(find.text('You paid, split equally'), findsNothing);
    });

    shellTest('date row changes occurredOn sent to server', (tester) async {
      final api = _api();
      await _open(tester, api);
      await _drawer(tester);
      await _tap(tester, _chip('Rohan Mehta'));
      await _details(tester);
      expect(find.text('Today'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('split-date-row')));
      await _tap(tester, find.byKey(const ValueKey('date-day-5')));
      await _tap(tester, find.byKey(const ValueKey('date-done')));
      expect(find.text('5 Dec'), findsOneWidget);

      await _tap(tester, find.text('Save split'));
      expect(_body(api, 'POST', _post)['occurredOn'], '2026-12-05');
    });

    shellTest('the calendar opens on the payment day and stops at today', (
      tester,
    ) async {
      await _open(tester, _api());
      await _drawer(
        tester,
        args: SplitNewArgs(
          paise: 120000,
          txnId: 1,
          occurredOn: DateTime(2026, 11, 20),
        ),
      );
      await _tap(tester, _chip('Rohan Mehta'));
      await _details(tester);
      await _tap(tester, find.byKey(const ValueKey('split-date-row')));
      expect(find.text('November 2026'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('date-next')));
      expect(find.text('December 2026'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('date-day-13')),
        warnIfMissed: false,
      );
      await _tap(tester, find.byKey(const ValueKey('date-preset-0')));
      await _tap(tester, find.byKey(const ValueKey('date-done')));
      expect(find.text('Today'), findsOneWidget);
    });

    shellTest('note sent', (tester) async {
      final api = _api();
      await _open(tester, api);
      await _drawer(tester);
      await _tap(tester, _chip('Rohan Mehta'));
      await _details(tester);
      await _tap(tester, find.text('Add note'));
      await tester.enterText(
        find.byKey(const ValueKey('split-note-field')),
        'Dinner at Toit',
      );
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Save split'));
      expect(_body(api, 'POST', _post)['note'], 'Dinner at Toit');
    });

    shellTest('save from txn I paid calls setSplitShare with my share', (
      tester,
    ) async {
      final api = _api();
      final entry = await _open(tester, api);
      final total = entry.amount.value;
      final mine = total ~/ 4;
      api.on(
        'POST',
        _post,
        (_) => FakeReply(
          201,
          _saved(paise: total, shares: {meId: mine, rohanId: total - mine}),
        ),
      );
      await _splitFromTxnPage(tester, entry.id);
      await _tap(tester, _chip('Rohan Mehta'));
      await _details(tester);
      await _tap(tester, find.text('Save split'));

      expect((await _entry(tester, entry.id)).myShare, Paise(mine));
      expect(
        await tester.runAsync(() => _engine(tester).txnForSplit('e-new')),
        entry.id,
      );
    });

    shellTest('every try of one form sends the same clientId; a new form a new '
        'one', (tester) async {
      final api = _api();
      await _open(tester, api);
      api.reply('POST', _post, [
        const FakeReply(500, {'error': 'x'}),
        splitSaved,
      ]);
      Future<void> fill() async {
        await _drawer(tester);
        await _tap(tester, _chip('Rohan Mehta'));
        await _details(tester);
        await _tap(tester, find.text('Save split'));
      }

      await fill();
      await _tap(tester, find.text('Save split'));
      await fill();
      final ids = [
        for (final r in _sent(api, 'POST', _post)) (r.body! as Map)['clientId'],
      ];
      expect(ids, hasLength(3));
      expect(ids[0], isNotNull);
      expect(ids[1], ids[0]);
      expect(ids[2], isNot(ids[0]));
    });

    shellTest('a form changed after a saved try says so', (tester) async {
      final api = _api();
      await _open(tester, api);
      api.on(
        'POST',
        _post,
        (_) => const FakeReply(409, {'error': 'client_id_reused'}),
      );
      await _drawer(tester);
      await _tap(tester, _chip('Rohan Mehta'));
      await _details(tester);
      await _tap(tester, find.text('Save split'));
      expect(
        find.text('Your earlier try was saved. These changes were not.'),
        findsOneWidget,
      );
    });

    shellTest('closing the drawer while saving still links the payment', (
      tester,
    ) async {
      final api = _api();
      final entry = await _open(tester, api);
      final total = entry.amount.value;
      api.on(
        'POST',
        _post,
        (_) => FakeReply(
          201,
          _saved(paise: total, shares: {meId: 100, rohanId: total - 100}),
        ),
      );
      await _splitFromTxnPage(tester, entry.id);
      await _tap(tester, _chip('Rohan Mehta'));
      await _details(tester);
      final answer = Completer<void>();
      api.gate = answer.future;
      await _tap(tester, find.text('Save split'));
      Navigator.of(tester.element(find.byType(SplitForm))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(SplitForm), findsNothing);
      api.gate = null;
      answer.complete();
      await tester.pumpAndSettle();

      expect((await _entry(tester, entry.id)).myShare?.value, 100);
      expect(
        await tester.runAsync(() => _engine(tester).txnForSplit('e-new')),
        entry.id,
      );
      expect(tester.takeException(), isNull);
    });

    shellTest('save where someone else paid does not link', (tester) async {
      final api = _api();
      final entry = await _open(tester, api);
      final total = entry.amount.value;
      api.on(
        'POST',
        _post,
        (_) => FakeReply(
          201,
          _saved(
            paise: total,
            payer: rohanId,
            shares: {meId: total ~/ 2, rohanId: total - total ~/ 2},
          ),
        ),
      );
      await _splitFromTxnPage(tester, entry.id);
      await _tap(tester, _chip('Rohan Mehta'));
      await splitNext(tester);
      await _tap(tester, find.text('Rohan Mehta paid, split equally'));
      await _details(tester);
      await _tap(tester, find.text('Save split'));

      expect(_body(api, 'POST', _post)['payerUserId'], rohanId);
      expect((await _entry(tester, entry.id)).myShare, isNull);
      expect(
        await tester.runAsync(() => _engine(tester).txnForSplit('e-new')),
        isNull,
      );
    });

    shellTest('a credit that cannot hold a share never fails the save', (
      tester,
    ) async {
      final api = _api();
      final entry = await _open(tester, api, messages: ['hdfc_upi_credit']);
      api.on(
        'POST',
        _post,
        (_) => FakeReply(
          201,
          _saved(
            paise: entry.amount.value,
            shares: {meId: 1000, rohanId: entry.amount.value - 1000},
          ),
        ),
      );
      await _drawer(
        tester,
        args: SplitNewArgs(paise: entry.amount.value, txnId: entry.id),
      );
      await _tap(tester, _chip('Rohan Mehta'));
      await _details(tester);
      await _tap(tester, find.text('Save split'));

      expect(_sent(api, 'POST', _post), hasLength(1));
      await _tap(tester, find.byKey(const ValueKey('saved-done')));
      expect(find.byType(SplitForm), findsNothing);
      expect(find.text('Could not save the split. Try again.'), findsNothing);
      expect((await _entry(tester, entry.id)).myShare, isNull);
    });

    shellTest('linkShare with an unknown payment does not throw', (
      tester,
    ) async {
      await _open(tester, _api());
      final saved = Expense.fromJson(_saved(paise: 1000, shares: {meId: 1000}));
      await tester.runAsync(
        () =>
            linkShare(_engine(tester), txnId: 987654, saved: saved, meId: meId),
      );
    });

    shellTest('linkShare keeps the part of the payment that was not split', (
      tester,
    ) async {
      final entry = await _open(tester, _api());
      final paid = entry.amount.value;
      // Split 600 paise of the payment; the user's share of the split is 200.
      expect(paid, greaterThan(600));
      final saved = Expense.fromJson(
        _saved(paise: 600, shares: {meId: 200, rohanId: 400}),
      );
      await _write(
        tester,
        linkShare(_engine(tester), txnId: entry.id, saved: saved, meId: meId),
      );
      final after = await _entry(tester, entry.id);
      expect(after.amount, Paise(paid - 400));
      expect(after.paidAmount, Paise(paid));
    });

    shellTest('linkShare stores a share above the payment', (tester) async {
      final entry = await _open(tester, _api());
      final paid = entry.amount.value;
      // The payment is one part of the split; the rest was paid in cash.
      final saved = Expense.fromJson(
        _saved(
          paise: paid * 2,
          shares: {meId: paid + 100, rohanId: paid - 100},
        ),
      );
      await _write(
        tester,
        linkShare(_engine(tester), txnId: entry.id, saved: saved, meId: meId),
      );
      final after = await _entry(tester, entry.id);
      expect(after.splitId, saved.id);
      expect(after.myShare, Paise(paid + 100));
      expect(after.amount, Paise(paid));
    });

    shellTest('split edit from detail updates the linked txn share', (
      tester,
    ) async {
      final api = _api();
      final entry = await _open(tester, api);
      final total = entry.amount.value;
      final half = total ~/ 2;
      await _write(
        tester,
        _engine(
          tester,
        ).setSplitShare(entry.id, splitId: 'e-new', myShare: Paise(half)),
      );
      api.on(
        'PATCH',
        _patch,
        (_) => FakeReply(
          200,
          _saved(paise: total, shares: {meId: 0, rohanId: total}),
        ),
      );
      final editing = Expense.fromJson(
        _saved(paise: total, shares: {meId: half, rohanId: total - half}),
      );
      await _drawer(tester, editing: editing);

      expect(find.text('Edit split'), findsOneWidget);
      expect(find.text('Paid by you · by exact amounts'), findsOneWidget);
      await _tap(tester, find.text('Paid by you · by exact amounts'));
      await _tap(tester, find.text('You are owed the full amount'));
      await _details(tester);
      await _tap(tester, find.text('Save split'));

      final patch = _body(api, 'PATCH', _patch);
      expect(patch['shares'], [
        {'userId': rohanId, 'paise': total},
      ]);
      expect((await _entry(tester, entry.id)).myShare, const Paise(0));
    });

    shellTest('edit does not request a ticket', (tester) async {
      final api = _api();
      await _open(tester, api);
      final editing = Expense.fromJson(
        _saved(paise: 1000, shares: {meId: 500, rohanId: 500}),
      );
      api.on(
        'PATCH',
        _patch,
        (_) => FakeReply(
          200,
          _saved(paise: 1000, shares: {meId: 500, rohanId: 500}),
        ),
      );
      await _drawer(tester, editing: editing);
      await _details(tester);
      await _tap(tester, find.text('Save split'));

      expect(_sent(api, 'POST', _post), isEmpty);
      expect(_sent(api, 'POST', _ticket), isEmpty);
      // Nothing changed: nothing goes out at all, the drawer just closes.
      expect(_sent(api, 'PATCH', _patch), isEmpty);
    });

    for (final groupId in <String?>[null, flatId]) {
      shellTest('editing a split keeps a payer who has no open balance '
          '(${groupId == null ? 'one to one' : 'group'})', (tester) async {
        const ghostId = '00000000-0000-4000-8000-0000000000e9';
        final split = _saved(
          paise: 1000,
          payer: ghostId,
          groupId: groupId,
          shares: {meId: 400, ghostId: 600},
        );
        final api = _api(reply: split);
        await _open(tester, api);
        await _drawer(tester, editing: Expense.fromJson(split));
        // Known by the split itself, not by the people list.
        await _details(tester);
        await _tap(tester, find.text('Save split'));
        // Payer and shares are untouched: nothing is sent.
        expect(_sent(api, 'PATCH', _patch), isEmpty);
      });
    }

    shellTest('a person taken off an edit stays off the saved shares', (
      tester,
    ) async {
      final split = _saved(paise: 1000, shares: {meId: 500, rohanId: 500});
      final api = _api(reply: split);
      await _open(tester, api);
      await _drawer(tester, editing: Expense.fromJson(split));
      // Rohan off, Priya on: exactly two people share it, split equally.
      await _tap(tester, splitStep('who'));
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, _chip('Priya Nair'));
      await splitNext(tester);
      expect(
        find.descendant(
          of: find.byType(SplitHow),
          matching: find.text('Rohan Mehta'),
        ),
        findsNothing,
      );
      await _tap(
        tester,
        find.byKey(const ValueKey('split-how-quick-you-paid')),
      );
      await _details(tester);
      await _tap(tester, find.text('Save split'));

      final shares = _body(api, 'PATCH', _patch)['shares']! as List;
      expect(shares, [
        {'userId': meId, 'paise': 500},
        {'userId': priyaId, 'paise': 500},
      ]);
    });

    shellTest('the header shows the amount even without a payee', (
      tester,
    ) async {
      await _open(tester, _api());
      await _drawer(tester);
      expect(find.text('Split ₹1,200'), findsOneWidget);
    });

    shellTest('a taken-off person comes back with a tap on their chip', (
      tester,
    ) async {
      final split = _saved(paise: 1000, shares: {meId: 500, rohanId: 500});
      final api = _api(reply: split);
      await _open(tester, api);
      await _drawer(tester, editing: Expense.fromJson(split));
      await _tap(tester, splitStep('who'));
      await _tap(tester, _chip('Rohan Mehta'));
      expect(
        tester.widget<PersonGridTile>(_chip('Rohan Mehta')).selected,
        isFalse,
      );
      await _tap(tester, _chip('Rohan Mehta'));
      expect(
        tester.widget<PersonGridTile>(_chip('Rohan Mehta')).selected,
        isTrue,
      );
      // An edit reaches Details from the step header.
      await _tap(tester, splitStep('details'));
      await _tap(tester, find.text('Save split'));
      expect(_sent(api, 'PATCH', _patch), isEmpty);
    });

    shellTest('editing a group split shows only the people on it as in', (
      tester,
    ) async {
      final split = _saved(
        paise: 1000,
        groupId: flatId,
        shares: {meId: 500, rohanId: 500},
      );
      final api = _api(reply: split);
      await _open(tester, api);
      await _drawer(tester, editing: Expense.fromJson(split));
      await _tap(tester, splitStep('who'));
      expect(
        tester.widget<PersonGridTile>(_chip('Rohan Mehta')).selected,
        isTrue,
      );
      // The members wrap: none is off the side of the drawer.
      expect(find.byKey(const ValueKey('split-people-row')), findsNothing);
      // Priya is a member but not on the split: off until added.
      expect(
        tester.widget<PersonGridTile>(_chip('Priya Nair')).selected,
        isFalse,
      );
      await _tap(tester, splitStep('details'));
      await _tap(tester, find.text('Save split'));
      expect(_sent(api, 'PATCH', _patch), isEmpty);
    });

    shellTest('a member who left but is on the split stays, and can be taken '
        'off', (tester) async {
      const ghostId = '00000000-0000-4000-8000-0000000000e9';
      final split = _saved(
        paise: 1000,
        groupId: flatId,
        shares: {meId: 500, ghostId: 500},
      );
      final api = _api(reply: split);
      await _open(tester, api);
      await _drawer(tester, editing: Expense.fromJson(split));
      await _tap(tester, splitStep('who'));
      expect(find.text('Left group'), findsOneWidget);
      expect(tester.widget<PersonGridTile>(_chip('Someone')).selected, isTrue);
      await _tap(tester, _chip('Someone'));
      expect(tester.widget<PersonGridTile>(_chip('Someone')).selected, isFalse);
      await _tap(tester, _chip('Rohan Mehta'));
      await splitNext(tester);
      await _tap(
        tester,
        find.byKey(const ValueKey('split-how-quick-you-paid')),
      );
      await _details(tester);
      await _tap(tester, find.text('Save split'));
      final shares = _body(api, 'PATCH', _patch)['shares']! as List;
      expect(shares, [
        {'userId': meId, 'paise': 500},
        {'userId': rohanId, 'paise': 500},
      ]);
    });

    shellTest('delete clears the share', (tester) async {
      final api = _api();
      final entry = await _open(tester, api);
      await _write(
        tester,
        _engine(
          tester,
        ).setSplitShare(entry.id, splitId: 'e-new', myShare: const Paise(100)),
      );
      expect((await _entry(tester, entry.id)).myShare, const Paise(100));

      await _write(
        tester,
        deleteSplitLinked(
          _container(tester).read(splitsRepositoryProvider),
          _engine(tester),
          'e-new',
        ),
      );
      expect(_sent(api, 'DELETE', _patch), hasLength(1));
      expect((await _entry(tester, entry.id)).myShare, isNull);
    });

    shellTest('chooser lists recently used group first', (tester) async {
      final api = _api(
        base: splitsApi(
          groups: [
            for (final (id, name) in [
              (flatId, 'Flat 302'),
              ('00000000-0000-4000-8000-0000000000a2', 'Goa trip'),
            ])
              {
                'id': id,
                'name': name,
                'createdAt': '2026-12-01T00:00:00.000Z',
                'memberCount': 3,
              },
          ],
        ),
      );
      final keys = MemoryKeyStore()..values[dataOwnerKeyName] = meId.codeUnits;
      await SplitSnapshotStore(keys, meId).write(
        SplitSnapshot(
          meId: meId,
          groups: const [],
          people: const [],
          groupMembers: const {},
          lastUsedAt: {
            '00000000-0000-4000-8000-0000000000a2': DateTime.utc(2026, 12, 10),
            flatId: DateTime.utc(2026, 12, 1),
            priyaId: DateTime.utc(2026, 12, 11),
          },
        ),
      );
      await _open(tester, api, keys: keys);
      await _drawer(tester);

      // Chips wrap, so reading order is the row first, then the column.
      bool before(Finder a, Finder b) {
        final x = tester.getTopLeft(a);
        final y = tester.getTopLeft(b);
        return x.dy < y.dy || (x.dy == y.dy && x.dx < y.dx);
      }

      expect(before(_group('Goa trip'), _group('Flat 302')), isTrue);
      expect(before(_chip('Priya Nair'), _chip('Rohan Mehta')), isTrue);
    });

    shellTest('groups tied on use are ordered by name', (tester) async {
      final api = _api(
        base: splitsApi(
          groups: [
            for (final (id, name) in [
              (flatId, 'Zed crew'),
              ('00000000-0000-4000-8000-0000000000a2', 'alpha trip'),
            ])
              {
                'id': id,
                'name': name,
                'createdAt': '2026-12-01T00:00:00.000Z',
                'memberCount': 3,
              },
          ],
        ),
      );
      await _open(tester, api);
      await _drawer(tester);
      final a = tester.getTopLeft(_group('alpha trip'));
      final z = tester.getTopLeft(_group('Zed crew'));
      expect(a.dy < z.dy || (a.dy == z.dy && a.dx < z.dx), isTrue);
    });

    shellTest('saving remembers the people as recently used', (tester) async {
      final api = _api();
      final keys = MemoryKeyStore()..values[dataOwnerKeyName] = meId.codeUnits;
      await SplitSnapshotStore(keys, meId).write(
        const SplitSnapshot(
          meId: meId,
          groups: [],
          people: [],
          groupMembers: {},
        ),
      );
      await _open(tester, api, keys: keys);
      await _drawer(tester);
      await _tap(tester, _chip('Rohan Mehta'));
      await _details(tester);
      await _tap(tester, find.text('Save split'));

      final copy = await tester.runAsync(
        () => SplitSnapshotStore(keys, meId).read(),
      );
      expect(copy!.lastUsedAt.keys, contains(rohanId));
    });
  });

  group('how step', () {
    for (final size in [const Size(390, 844), const Size(320, 568)]) {
      shellTest('the amount stays in view over the keypad at $size', (
        tester,
      ) async {
        await _open(tester, _api());
        await _drawer(tester);
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        await _tap(tester, _chip('Rohan Mehta'));
        await splitNext(tester);
        await showWays(tester);
        await _tap(tester, find.byKey(const ValueKey('split-how-tab-1')));
        await shoot(tester, 'pad-${size.width.round()}', size: size);
        // The amount being typed, whole and above the keys.
        final total = find.byKey(const ValueKey('amount-total'));
        expect(total.hitTestable(), findsOneWidget);
        final sheet = tester.getRect(find.byType(FincyBottomSheet));
        expect(tester.getRect(total).top, greaterThan(sheet.top));
        expect(
          find.byKey(const ValueKey('amount-key-1')).hitTestable(),
          findsOneWidget,
        );
      });
    }
  });

  group('who step', () {
    Finder search(String which) => find.byKey(ValueKey('split-search-$which'));

    shellTest('picking a group fills its members; each can come off', (
      tester,
    ) async {
      await _open(tester, _api());
      await _drawer(tester);
      bool on(String n) => tester.widget<PersonGridTile>(_chip(n)).selected!;
      expect(on('Rohan Mehta'), isFalse);
      await _tap(tester, _group('Flat 302'));
      expect(on('Rohan Mehta'), isTrue);
      expect(on('Priya Nair'), isTrue);
      await _tap(tester, _chip('Rohan Mehta'));
      expect(on('Rohan Mehta'), isFalse);
      await splitNext(tester);
      await showWays(tester);
      Finder inHow(String n) =>
          find.descendant(of: find.byType(SplitHow), matching: find.text(n));
      expect(inHow('Priya Nair'), findsWidgets);
      expect(inHow('Rohan Mehta'), findsNothing);
      // Back keeps the picks; picking the group again brings Rohan back.
      await _tap(tester, find.byKey(const ValueKey('split-step-back')));
      expect(on('Rohan Mehta'), isFalse);
      await _tap(tester, _group('Flat 302'));
      await _tap(tester, _group('Flat 302'));
      expect(on('Rohan Mehta'), isTrue);
    });

    shellTest('a group limits People to its members and search covers only '
        'them', (tester) async {
      await _open(tester, _api(), keys: await keysWithKabir());
      await _drawer(tester);
      expect(_chip('Kabir Shah'), findsNothing);
      expect(find.byKey(const ValueKey('split-contacts')), findsOneWidget);
      await _tap(tester, _group('Flat 302'));
      // Everyone outside the group, and the way to the contacts, are gone.
      expect(_chip('Kabir Shah'), findsNothing);
      expect(find.byKey(const ValueKey('split-contacts')), findsNothing);
      expect(_chip('Rohan Mehta'), findsOneWidget);
      expect(_chip('Priya Nair'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('split-search-people')),
        'kab',
      );
      await tester.pumpAndSettle();
      expect(find.text('No match'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('split-search-people')),
        'pri',
      );
      await tester.pumpAndSettle();
      expect(_chip('Priya Nair'), findsOneWidget);
      expect(_chip('Rohan Mehta'), findsNothing);
    });

    shellTest('a group clears individuals; no group frees the choice again', (
      tester,
    ) async {
      final api = _api();
      await _open(tester, api, keys: await keysWithKabir());
      await _drawer(tester);
      bool on(String n) => tester.widget<PersonGridTile>(_chip(n)).selected!;
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, _group('Flat 302'));
      expect(on('Rohan Mehta'), isTrue);
      expect(on('Priya Nair'), isTrue);
      await _tap(tester, _group('Flat 302'));
      // Back to individuals: nobody is picked, everyone on Fincy is on offer.
      expect(on('Rohan Mehta'), isFalse);
      expect(on('Priya Nair'), isFalse);
      expect(_chip('Kabir Shah'), findsNothing);
      await _tap(tester, _chip('Priya Nair'));
      await _details(tester);
      await _tap(tester, find.text('Save split'));
      final body = _body(api, 'POST', _post);
      expect(body['groupId'], isNull);
      expect(body['shares'], hasLength(2));
    });

    shellTest('search filters both sections', (tester) async {
      await _open(tester, _api());
      await _drawer(tester);
      await tester.enterText(search('people'), 'pri');
      await tester.pumpAndSettle();
      expect(_chip('Priya Nair'), findsOneWidget);
      expect(_chip('Rohan Mehta'), findsNothing);
      await tester.enterText(search('people'), 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('No match'), findsOneWidget);
      await tester.enterText(search('groups'), 'goa');
      await tester.pumpAndSettle();
      expect(_group('Flat 302'), findsNothing);
      expect(find.text('No match'), findsNWidgets(2));
      await tester.enterText(search('groups'), 'flat');
      await tester.pumpAndSettle();
      expect(_group('Flat 302'), findsOneWidget);
    });

    shellTest('people are ordered by how often they were used', (tester) async {
      final keys = MemoryKeyStore()..values[dataOwnerKeyName] = meId.codeUnits;
      await SplitSnapshotStore(keys, meId).write(
        SplitSnapshot(
          meId: meId,
          groups: const [],
          people: const [],
          groupMembers: const {},
          lastUsedAt: {
            priyaId: DateTime.utc(2026, 12, 1),
            rohanId: DateTime.utc(2026, 12, 11),
          },
          useCount: {priyaId: 5, rohanId: 1},
        ),
      );
      await _open(tester, _api(), keys: keys);
      await _drawer(tester);
      final p = tester.getTopLeft(_chip('Priya Nair'));
      final r = tester.getTopLeft(_chip('Rohan Mehta'));
      expect(p.dy < r.dy || (p.dy == r.dy && p.dx < r.dx), isTrue);
    });

    shellTest('saving counts one more use', (tester) async {
      final keys = MemoryKeyStore()..values[dataOwnerKeyName] = meId.codeUnits;
      await SplitSnapshotStore(keys, meId).write(
        const SplitSnapshot(
          meId: meId,
          groups: [],
          people: [],
          groupMembers: {},
          useCount: {rohanId: 2},
        ),
      );
      await _open(tester, _api(), keys: keys);
      await _drawer(tester);
      await _tap(tester, _chip('Rohan Mehta'));
      await _details(tester);
      await _tap(tester, find.text('Save split'));
      final copy = await tester.runAsync(
        () => SplitSnapshotStore(keys, meId).read(),
      );
      expect(copy!.useCount[rohanId], 3);
    });

    shellTest('the steps keep their state going back', (tester) async {
      await _open(tester, _api());
      await _drawer(tester);
      await _tap(tester, _chip('Rohan Mehta'));
      await splitNext(tester);
      await _tap(
        tester,
        find.byKey(const ValueKey('split-how-quick-you-owed')),
      );
      // Details, then back to How, then back to Who.
      expect(find.text('Save split'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('split-step-back')));
      expect(find.byType(SplitHow), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('split-step-back')));
      expect(
        tester.widget<PersonGridTile>(_chip('Rohan Mehta')).selected,
        isTrue,
      );
      // Forward steps are only reached with Next; earlier ones by tapping.
      await splitToDetails(tester);
      await _tap(tester, splitStep('who'));
      expect(find.text('Next'), findsOneWidget);
    });

    shellTest('an edit opens on Details with Who and How reachable', (
      tester,
    ) async {
      final split = _saved(paise: 1000, shares: {meId: 500, rohanId: 500});
      await _open(tester, _api(reply: split));
      await _drawer(tester, editing: Expense.fromJson(split));
      expect(find.text('Save split'), findsOneWidget);
      expect(find.text('Next'), findsNothing);
      await _tap(tester, splitStep('how'));
      expect(find.byType(SplitHow), findsOneWidget);
      await _tap(tester, splitStep('who'));
      expect(find.text('Next'), findsOneWidget);
    });

    shellTest('a person not on Fincy shows the join line with Invite', (
      tester,
    ) async {
      await _open(tester, _api(), keys: await keysWithKabir());
      await _drawer(tester);
      await pickSaved(tester, 'Kabir Shah');
      expect(
        find.text('Kabir Shah needs to join Fincy first. Invite them.'),
        findsOneWidget,
      );
      expect(find.text('Invite'), findsOneWidget);
      await _tap(tester, find.text('Invite'));
      expect(find.text('Invite to Fincy'), findsOneWidget);
    });

    shellTest('system Back goes a step back and keeps what was typed', (
      tester,
    ) async {
      await _open(tester, _api());
      await _drawer(tester);
      await _tap(tester, _chip('Rohan Mehta'));
      await splitNext(tester);
      await showWays(tester);
      await _tap(tester, find.byKey(const ValueKey('split-how-tab-1')));
      await splitPadType(tester, 'me', '900');
      await splitPadType(tester, rohanId, '300');
      final typed = splitAmountText(tester, 'me');
      // Back closes the open pad first, and only that.
      await _tap(tester, find.byKey(const ValueKey('split-how-amount-me')));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(splitAmountText(tester, 'me'), typed);
      // How → Who, with the amounts still there on the way back.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await splitNext(tester);
      expect(splitAmountText(tester, 'me'), typed);
      await splitHowDone(tester);
      // Details → How → Who, then Back leaves.
      for (var i = 0; i < 2; i++) {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(SplitForm), findsOneWidget);
      }
      expect(find.text('Next'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(SplitForm), findsNothing);
    });

    shellTest('a tap outside and a swipe down still dismiss a later step', (
      tester,
    ) async {
      await _open(tester, _api());
      await _drawer(tester);
      await _tap(tester, _chip('Rohan Mehta'));
      await _details(tester);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.byType(SplitForm), findsNothing);

      await _drawer(tester);
      await _tap(tester, _chip('Rohan Mehta'));
      await splitNext(tester);
      await showWays(tester);
      await _tap(tester, find.byKey(const ValueKey('split-how-amount-me')));
      await tester.fling(
        find.byKey(const ValueKey('sheet-grab')),
        const Offset(0, 500),
        1500,
      );
      await tester.pumpAndSettle();
      expect(find.byType(SplitForm), findsNothing);
    });

    shellTest('more than the server takes is refused before any request', (
      tester,
    ) async {
      final api = _api();
      await _open(tester, api);
      // A payment of ₹2 crore.
      await _drawer(tester, args: const SplitNewArgs(paise: 2000000000));
      await _tap(tester, _chip('Rohan Mehta'));
      expect(
        find.text(
          'The most you can split or settle at once is ₹1,00,00,000. Enter a '
          'smaller amount.',
        ),
        findsOneWidget,
      );
      await splitNext(tester);
      expect(find.byType(SplitHow), findsNothing);
      expect(api.count('POST', _post), 0);
    });

    shellTest('a note typed by hand stops at what the server takes', (
      tester,
    ) async {
      await _open(tester, _api());
      await _drawer(tester, args: const SplitNewArgs());
      await _tap(tester, find.byKey(const ValueKey('split-pay-mode-1')));
      expect(
        tester
            .widget<TextField>(
              find.widgetWithText(TextField, 'What was it for?'),
            )
            .maxLength,
        1000,
      );
    });

    shellTest('a split under ₹1 says so and goes no further (#257)', (
      tester,
    ) async {
      final api = _api();
      await _open(tester, api);
      await _drawer(tester, args: const SplitNewArgs(paise: 99));
      await _tap(tester, _chip('Rohan Mehta'));
      expect(find.text('A split should be ₹1 or more.'), findsOneWidget);
      await splitNext(tester);
      expect(find.byType(SplitHow), findsNothing);
      expect(api.count('POST', _post), 0);
    });

    shellTest('a payment with paise is split by its exact amount', (
      tester,
    ) async {
      final api = _api();
      await _open(tester, api);
      await _drawer(tester, args: const SplitNewArgs(paise: 9950));
      await _tap(tester, _chip('Rohan Mehta'));
      await _details(tester);
      await _tap(tester, find.text('Save split'));
      final body = _body(api, 'POST', _post);
      expect(body['paise'], 9950);
      expect(
        [
          for (final share in body['shares']! as List<Object?>)
            (share! as Map)['paise'],
        ],
        [4975, 4975],
      );
    });

    shellTest('a share under ₹1 says so and is not saved (#257)', (
      tester,
    ) async {
      final api = _api();
      await _open(tester, api);
      await _drawer(tester, args: const SplitNewArgs(paise: 150));
      await _tap(tester, _chip('Rohan Mehta'));
      await splitNext(tester);
      await showWays(tester);
      expect(
        find.text("Each person's share should be ₹1 or more."),
        findsWidgets,
      );
      expect(api.count('POST', _post), 0);
    });

    shellTest('an older split with small shares keeps them (#257)', (
      tester,
    ) async {
      final split = _saved(paise: 90, shares: {meId: 45, rohanId: 45});
      final api = _api(reply: split);
      await _open(tester, api);
      await _drawer(tester, editing: Expense.fromJson(split));
      await _details(tester);
      expect(find.textContaining('should be ₹1 or more'), findsNothing);
      // The How step takes them too.
      await _tap(tester, splitStep('how'));
      expect(find.textContaining('should be ₹1 or more'), findsNothing);
      await splitHowDone(tester);
      final note = find.byKey(const ValueKey('split-note-field'));
      await _tap(tester, find.text('Add note'));
      await tester.enterText(note, 'Tea');
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Save split'));
      expect(api.count('PATCH', _patch), 1);
    });
  });
}
