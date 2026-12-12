import 'dart:async';
import 'dart:convert';

import 'package:fincy/app/local_data.dart' show dataOwnerKeyName;
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/splits/split_form.dart';
import 'package:fincy/features/splits/split_form_popup.dart';
import 'package:fincy/features/splits/split_how.dart';
import 'package:fincy/features/splits/split_snapshot.dart';
import 'package:fincy/features/splits/splits_widgets.dart'
    show NotConnectedNotice, ServerPartNotice;
import 'package:fincy/widgets/fincy_bottom_sheet.dart';
import 'package:fincy/features/splits/splits_models.dart';
import 'package:fincy/features/splits/splits_repository.dart';
import 'package:fincy/widgets/dot_matrix.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/fake_api.dart';
import '../../support/memory_key_store.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

const _post = '/v1/splits';
const _ticket = '/v1/splits/ticket';

FakeApi _api({
  List<FakeReply> posts = const [splitSaved],
  List<FakeReply> tickets = const [
    FakeReply(200, {'ticket': 'tk-1'}),
  ],
}) => splitsApi()
  ..reply('POST', _post, posts)
  ..reply('POST', _ticket, tickets);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _fill(WidgetTester tester, String label, String value) async {
  await tester.enterText(find.widgetWithText(TextField, label), value);
  await tester.pumpAndSettle();
}

/// Amount 100 shared with Rohan, then Save.
Future<void> _saveWithRohan(WidgetTester tester) async {
  await _fill(tester, 'Amount (₹)', '100');
  await _tap(tester, find.widgetWithText(FilterChip, 'Rohan Mehta'));
  await _tap(tester, find.text('Save split'));
}

BuildContext _context(WidgetTester tester) =>
    tester.element(find.byType(Scaffold).first);

/// Shows a popup-hosted form over the Splits tab; [results] and [opened]
/// collect what the host hears.
Future<void> _openPopup(
  WidgetTester tester, {
  required List<SplitResult> results,
  required List<String> opened,
  SplitNewArgs args = const SplitNewArgs(),
}) async {
  showDialog<void>(
    context: _context(tester),
    builder: (_) => Dialog.fullscreen(
      child: SplitForm(
        args: args,
        host: SplitFormHost.popup,
        onDone: results.add,
        onOpenApp: opened.add,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _tab(int i) => find.byKey(ValueKey('split-how-tab-$i'));

Finder _field(String id) => find.byKey(ValueKey('split-how-field-$id'));

/// Opens the How to split step, sets the payer, the tab and the typed
/// amounts, then taps Done.
Future<void> _howStep(
  WidgetTester tester, {
  String? payer,
  int? tab,
  Map<String, String> amounts = const {},
}) async {
  await _tap(tester, find.byType(SplitHowRow));
  if (payer != null) {
    await _tap(tester, find.byKey(ValueKey('split-how-payer-$payer')));
  }
  if (tab != null) await _tap(tester, _tab(tab));
  for (final e in amounts.entries) {
    await tester.enterText(_field(e.key), e.value);
  }
  await tester.pumpAndSettle();
  await _tap(tester, find.byKey(const ValueKey('split-how-done')));
}

const _popupArgs = SplitNewArgs(
  paise: 120000,
  note: 'Diya Gupta',
  payee: 'Diya Gupta',
  sourceLine: 'slice · Card · Today, 1:07 pm',
);

Finder _pinnedLine(String text) => find.text(text);

Future<MemoryKeyStore> _keysWithCopy(List<Member> people) async {
  final keys = MemoryKeyStore()..values[dataOwnerKeyName] = meId.codeUnits;
  await SplitSnapshotStore(keys, meId).write(
    SplitSnapshot(
      meId: meId,
      groups: const [Group(id: flatId, name: 'Flat 302', memberCount: 3)],
      people: people,
      groupMembers: const {},
    ),
  );
  return keys;
}

/// Everything hangs; with [balances] given, me and groups answer at once and
/// balances answer when it completes.
List<Override> _hanging([Completer<List<Balance>>? balances]) => [
  meIdProvider.overrideWith(
    (ref) => balances == null ? Completer<String>().future : Future.value(meId),
  ),
  groupsProvider.overrideWith(
    (ref) => balances == null
        ? Completer<List<Group>>().future
        : Future.value(const <Group>[]),
  ),
  balancesProvider.overrideWith(
    (ref) => (balances ?? Completer<List<Balance>>()).future,
  ),
];

Finder _chip(String name) => find.widgetWithText(FilterChip, name);

Finder _digits(String t) =>
    find.byWidgetPredicate((w) => w is DotMatrix && w.semanticsLabel == t);

void main() {
  group('split form', () {
    shellTest('save with txnId marks handled split', (tester) async {
      await openSplits(
        tester,
        _api(),
        messages: [
          fixtureSms('icici_upi_debit', receivedAt: DateTime.utc(2026, 12, 8)),
        ],
      );
      final engine = ProviderScope.containerOf(
        _context(tester),
      ).read(engineProvider);
      DateTime now() => DateTime.utc(2026, 12, 8, 12);
      final id = (await tester.runAsync(
        () => engine.watchTodayPayments(now: now).first,
      ))!.single.entry.id;

      GoRouter.of(
        _context(tester),
      ).push(Routes.splitNew, extra: SplitNewArgs(txnId: id));
      await tester.pumpAndSettle();
      await _saveWithRohan(tester);

      final left = (await tester.runAsync(
        () => engine.watchTodayPayments(now: now).first,
      ))!;
      expect(left, isEmpty);
    });

    shellTest('a markHandled failure after the save is not a save failure', (
      tester,
    ) async {
      final results = <SplitResult>[];
      final api = _api();
      await openSplits(tester, api);
      await _openPopup(
        tester,
        results: results,
        opened: [],
        args: const SplitNewArgs(txnId: 987654),
      );
      // The engine is gone by the time the save finishes: marking throws.
      await tester.runAsync(
        ProviderScope.containerOf(_context(tester)).read(engineProvider).close,
      );
      await _saveWithRohan(tester);
      expect(api.count('POST', _post), 1);
      expect(find.text('Could not save the split. Try again.'), findsNothing);
      expect(results, [SplitResult.saved]);
    });

    shellTest('a local-only split also marks the payment handled', (
      tester,
    ) async {
      final api = _api();
      final results = <SplitResult>[];
      await openSplits(
        tester,
        api,
        keys: await keysWithKabir(),
        messages: [
          fixtureSms('icici_upi_debit', receivedAt: DateTime.utc(2026, 12, 8)),
        ],
      );
      final engine = ProviderScope.containerOf(
        _context(tester),
      ).read(engineProvider);
      DateTime now() => DateTime.utc(2026, 12, 8, 12);
      final id = (await tester.runAsync(
        () => engine.watchTodayPayments(now: now).first,
      ))!.single.entry.id;
      await _openPopup(
        tester,
        results: results,
        opened: [],
        args: SplitNewArgs(txnId: id),
      );
      await _fill(tester, 'Amount (₹)', '100');
      await _tap(tester, find.widgetWithText(FilterChip, 'Kabir Shah'));
      await _tap(tester, find.text('Save split'));
      expect(results, [SplitResult.savedLocal]);
      expect(api.count('POST', _post), 0);
      final left = (await tester.runAsync(
        () => engine.watchTodayPayments(now: now).first,
      ))!;
      expect(left, isEmpty);
    });

    shellTest('popup countdown and limit fit 320 dp at 200% text', (
      tester,
    ) async {
      final api = _api(
        posts: const [
          FakeReply(409, {'error': 'countdown_required'}),
        ],
      );
      await openSplits(tester, api, size: const Size(320, 640), textScale: 2);
      await _openPopup(tester, results: [], opened: []);
      await _saveWithRohan(tester);
      expect(find.text('One moment'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 10));
      expect(tester.takeException(), isNull);
    });

    shellTest('popup limit fits 320 dp at 200% text', (tester) async {
      final api = _api(
        posts: const [
          FakeReply(402, {'error': 'split_limit'}),
        ],
      );
      await openSplits(tester, api, size: const Size(320, 640), textScale: 2);
      await _openPopup(tester, results: [], opened: []);
      await _saveWithRohan(tester);
      expect(find.text('See Premium'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    shellTest('popup save reports saved', (tester) async {
      final results = <SplitResult>[];
      await openSplits(tester, _api());
      await _openPopup(tester, results: results, opened: []);
      await _saveWithRohan(tester);
      expect(results, [SplitResult.saved]);
    });

    shellTest('a split with only people not on Fincy reports savedLocal', (
      tester,
    ) async {
      final api = _api();
      final results = <SplitResult>[];
      await openSplits(tester, api, keys: await keysWithKabir());
      await _openPopup(tester, results: results, opened: []);
      await _fill(tester, 'Amount (₹)', '100');
      await _tap(tester, find.widgetWithText(FilterChip, 'Kabir Shah'));
      await _tap(tester, find.text('Save split'));
      expect(results, [SplitResult.savedLocal]);
      expect(api.count('POST', _post), 0);
    });

    shellTest('popup countdown runs inline then retries with ticket', (
      tester,
    ) async {
      final api = _api(
        posts: const [
          FakeReply(409, {'error': 'countdown_required'}),
          splitSaved,
        ],
      );
      final results = <SplitResult>[];
      await openSplits(tester, api);
      await _openPopup(tester, results: results, opened: []);
      await _saveWithRohan(tester);

      expect(api.count('POST', _ticket), 1);
      expect(find.text('One moment'), findsOneWidget);
      expect(find.text('seconds to go'), findsOneWidget);
      expect(_digits('10'), findsOneWidget);
      final save = find.widgetWithText(FincyButton, 'Save split');
      expect(tester.widget<FincyButton>(save).onPressed, isNull);
      await tester.pump(const Duration(seconds: 10));
      expect(tester.widget<FincyButton>(save).onPressed, isNotNull);
      await tester.tap(save);
      await tester.pumpAndSettle();

      final posts = api.requests.where((r) => r.path == _post).toList();
      expect(posts, hasLength(2));
      expect((posts[1].body! as Map)['ticket'], 'tk-1');
      expect(results, [SplitResult.saved]);
    });

    shellTest('popup countdown: Go unlimited opens the paywall, Not now '
        'cancels', (tester) async {
      final api = _api(
        posts: const [
          FakeReply(409, {'error': 'countdown_required'}),
        ],
      );
      final results = <SplitResult>[];
      final opened = <String>[];
      await openSplits(tester, api);
      await _openPopup(tester, results: results, opened: opened);
      await _saveWithRohan(tester);
      await tester.tap(find.text('Go unlimited'));
      expect(opened, [Routes.paywall]);
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(results, [SplitResult.cancelled]);
    });

    shellTest('popup countdown: a failed ticket can be retried', (
      tester,
    ) async {
      final api = _api(
        posts: const [
          FakeReply(409, {'error': 'countdown_required'}),
        ],
        tickets: const [
          FakeReply(500, {}),
          FakeReply(200, {'ticket': 'tk-1'}),
        ],
      );
      await openSplits(tester, api);
      await _openPopup(tester, results: [], opened: []);
      await _saveWithRohan(tester);
      expect(find.text('Could not start the countdown'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pump();
      await tester.pump();
      expect(_digits('10'), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
    });

    shellTest('popup countdown: a failed ticket can be given up', (
      tester,
    ) async {
      final api = _api(
        posts: const [
          FakeReply(409, {'error': 'countdown_required'}),
        ],
        tickets: const [FakeReply(500, {})],
      );
      final results = <SplitResult>[];
      await openSplits(tester, api);
      await _openPopup(tester, results: results, opened: []);
      await _saveWithRohan(tester);
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(results, [SplitResult.cancelled]);
    });

    shellTest('popup limit shows See Premium and calls onOpenApp', (
      tester,
    ) async {
      final api = _api(
        posts: const [
          FakeReply(402, {'error': 'split_limit'}),
        ],
      );
      final results = <SplitResult>[];
      final opened = <String>[];
      await openSplits(tester, api);
      await _openPopup(tester, results: results, opened: opened);
      await _saveWithRohan(tester);

      expect(find.text("You've used today's free splits"), findsOneWidget);
      await tester.tap(find.text('See Premium'));
      expect(opened, [Routes.paywall]);
      // Not now goes back to the form, nothing is saved.
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(find.text('Save split'), findsOneWidget);
      expect(results, isEmpty);
    });

    shellTest('offline shows error and keeps form', (tester) async {
      final api = _api(posts: const [FakeReply(500, {})]);
      final results = <SplitResult>[];
      await openSplits(tester, api);
      await _openPopup(tester, results: results, opened: []);
      await _saveWithRohan(tester);

      expect(find.text('Could not save the split. Try again.'), findsOneWidget);
      expect(find.text('Save split'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.widgetWithText(TextField, 'Amount (₹)'))
            .controller!
            .text,
        '100',
      );
      expect(results, isEmpty);
    });
  });

  group('split form saved copy', () {
    shellTest('popup form shows from the saved copy with the network hanging', (
      tester,
    ) async {
      await openSplits(
        tester,
        splitsApi(),
        location: Routes.home,
        keys: await _keysWithCopy(const [
          Member(userId: rohanId, name: 'Rohan Mehta', orbHue: 'cyan'),
        ]),
        overrides: _hanging(),
      );
      await _openPopup(tester, results: [], opened: []);
      expect(_chip('Rohan Mehta'), findsOneWidget);
      expect(_chip('Flat 302'), findsOneWidget);
      expect(find.text('Loading your splits'), findsNothing);
      expect(find.byKey(const Key('split-chip-placeholder')), findsNothing);
    });

    shellTest('fresh data replaces the saved copy', (tester) async {
      final fresh = Completer<List<Balance>>();
      await openSplits(
        tester,
        splitsApi(),
        location: Routes.home,
        keys: await _keysWithCopy(const [Member(userId: rohanId, name: 'Old')]),
        overrides: _hanging(fresh),
      );
      await _openPopup(tester, results: [], opened: []);
      expect(_chip('Old'), findsOneWidget);
      fresh.complete(const [
        Balance(userId: rohanId, name: 'New', orbHue: 'cyan', netPaise: 1),
      ]);
      await tester.pumpAndSettle();
      expect(_chip('New'), findsOneWidget);
      expect(_chip('Old'), findsNothing);
    });

    shellTest('a picked person missing from fresh data is unpicked', (
      tester,
    ) async {
      final first = Completer<List<Balance>>();
      var calls = 0;
      final overrides = [
        meIdProvider.overrideWith((ref) async => meId),
        groupsProvider.overrideWith((ref) async => const <Group>[]),
        balancesProvider.overrideWith(
          (ref) => ++calls == 1
              ? first.future
              : Future.value(const [
                  Balance(
                    userId: rohanId,
                    name: 'Rohan Mehta',
                    orbHue: 'cyan',
                    netPaise: 1,
                  ),
                  Balance(
                    userId: priyaId,
                    name: 'Priya Nair',
                    orbHue: 'azure',
                    netPaise: 1,
                  ),
                ]),
        ),
      ];
      await openSplits(
        tester,
        splitsApi(),
        location: Routes.home,
        keys: await _keysWithCopy(const [
          Member(userId: rohanId, name: 'Rohan Mehta'),
        ]),
        overrides: overrides,
      );
      await _openPopup(tester, results: [], opened: []);
      await _tap(tester, _chip('Rohan Mehta'));
      expect(tester.widget<FilterChip>(_chip('Rohan Mehta')).selected, isTrue);
      first.complete(const [
        Balance(
          userId: priyaId,
          name: 'Priya Nair',
          orbHue: 'azure',
          netPaise: 1,
        ),
      ]);
      await tester.pumpAndSettle();
      expect(_chip('Rohan Mehta'), findsNothing);
      ProviderScope.containerOf(_context(tester)).invalidate(balancesProvider);
      await tester.pumpAndSettle();
      expect(tester.widget<FilterChip>(_chip('Rohan Mehta')).selected, isFalse);
    });

    shellTest('a person who leaves the split leaves its exact inputs', (
      tester,
    ) async {
      final fresh = Completer<List<Balance>>();
      await openSplits(
        tester,
        splitsApi(),
        location: Routes.home,
        keys: await _keysWithCopy(const [
          Member(userId: rohanId, name: 'Rohan Mehta'),
        ]),
        overrides: _hanging(fresh),
      );
      await _openPopup(tester, results: [], opened: []);
      await _fill(tester, 'Amount (₹)', '100');
      await _tap(tester, _chip('Rohan Mehta'));
      await _howStep(tester, tab: 1, amounts: {'me': '40', rohanId: '60'});
      expect(find.text('Paid by you · by exact amounts'), findsOneWidget);
      fresh.complete(const []);
      await tester.pumpAndSettle();
      // Rohan is gone from the fresh people: the type stays, the pick does not.
      expect(find.text('Paid by you · by exact amounts'), findsOneWidget);
      expect(_chip('Rohan Mehta'), findsNothing);
    });

    shellTest('a group opened remembers its members for the next popup', (
      tester,
    ) async {
      final keys = await openSplits(tester, splitsApi());
      await _openPopup(
        tester,
        results: [],
        opened: [],
        args: const SplitNewArgs(groupId: flatId),
      );
      final saved = (await SplitSnapshotStore(keys, meId).read())!;
      expect(
        saved.groupMembers[flatId]!.map((m) => m.name),
        contains('Priya Nair'),
      );
    });

    shellTest('a picked group draws its saved members while its detail loads', (
      tester,
    ) async {
      final keys = MemoryKeyStore()..values[dataOwnerKeyName] = meId.codeUnits;
      await SplitSnapshotStore(keys, meId).write(
        const SplitSnapshot(
          meId: meId,
          groups: [Group(id: flatId, name: 'Flat 302', memberCount: 3)],
          people: [],
          groupMembers: {
            flatId: [Member(userId: priyaId, name: 'Priya Nair')],
          },
        ),
      );
      await openSplits(
        tester,
        splitsApi(),
        location: Routes.home,
        keys: keys,
        overrides: [
          ..._hanging(),
          groupDetailProvider.overrideWith(
            (ref, id) => Completer<GroupDetail>().future,
          ),
        ],
      );
      await _openPopup(
        tester,
        results: [],
        opened: [],
        args: const SplitNewArgs(groupId: flatId),
      );
      expect(find.widgetWithText(FilterChip, 'Priya Nair'), findsOneWidget);
    });

    shellTest(
      'a group with no saved members and a hanging detail shows placeholders',
      (tester) async {
        await openSplits(
          tester,
          splitsApi(),
          location: Routes.home,
          keys: await _keysWithCopy(const []),
          overrides: [
            ..._hanging(),
            groupDetailProvider.overrideWith(
              (ref, id) => Completer<GroupDetail>().future,
            ),
          ],
        );
        await _openPopup(
          tester,
          results: [],
          opened: [],
          args: const SplitNewArgs(groupId: flatId),
        );
        expect(
          find.byKey(const Key('split-chip-placeholder')),
          findsNWidgets(3),
        );
      },
    );

    shellTest(
      'no copy and network hanging shows three placeholder chips and pending people',
      (tester) async {
        await openSplits(
          tester,
          splitsApi(),
          location: Routes.home,
          keys: await keysWithKabir(),
          overrides: _hanging(),
        );
        await _openPopup(tester, results: [], opened: []);
        expect(
          find.byKey(const Key('split-chip-placeholder')),
          findsNWidgets(3),
        );
        expect(_chip('Kabir Shah'), findsOneWidget);
        expect(find.text('Loading your splits'), findsNothing);
      },
    );
  });

  group('split popup sheet', () {
    List<SeenRequest> posts(FakeApi api) => api.requests
        .where((r) => r.method == 'POST' && r.path == _post)
        .toList();
    Map<String, Object?> body(FakeApi api) =>
        posts(api).single.body! as Map<String, Object?>;

    Future<FakeApi> open(
      WidgetTester tester, {
      List<SplitResult>? results,
      SplitNewArgs args = _popupArgs,
      FakeApi? api,
      MemoryKeyStore? keys,
    }) async {
      final fake = api ?? _api();
      await openSplits(tester, fake, keys: keys);
      await _openPopup(tester, results: results ?? [], opened: [], args: args);
      return fake;
    }

    shellTest('one sheet with the header, source line and chips', (
      tester,
    ) async {
      await open(tester);
      expect(find.byType(FincyBottomSheet), findsOneWidget);
      expect(find.text('Split ₹1,200 · Diya Gupta'), findsOneWidget);
      expect(find.text('slice · Card · Today, 1:07 pm'), findsOneWidget);
      Finder inSheet(String t) => find.descendant(
        of: find.byType(FincyBottomSheet),
        matching: find.text(t),
      );
      expect(inSheet('Groups'), findsOneWidget);
      expect(inSheet('People'), findsOneWidget);
      expect(find.text('Paid by you · split equally'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    shellTest('the pencil turns the amount into a field', (tester) async {
      await open(tester);
      await _tap(tester, find.byKey(const ValueKey('split-edit-amount')));
      final field = tester.widget<TextField>(
        find.widgetWithText(TextField, 'Amount (₹)'),
      );
      expect(field.controller!.text, '1200');
      expect(find.widgetWithText(TextField, 'What was it for?'), findsNothing);
      await _fill(tester, 'Amount (₹)', '900');
      expect(find.text('Split ₹900 · Diya Gupta'), findsOneWidget);
    });

    shellTest('close ends the flow without saving', (tester) async {
      final results = <SplitResult>[];
      final api = await open(tester, results: results);
      await _tap(tester, find.byKey(const ValueKey('split-close')));
      expect(results, [SplitResult.cancelled]);
      expect(posts(api), isEmpty);
    });

    shellTest('the how row opens the step in the same sheet and back keeps '
        'the plan', (tester) async {
      await open(tester);
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, find.byType(SplitHowRow));
      expect(find.byType(SplitHow), findsOneWidget);
      expect(find.byType(FincyBottomSheet), findsOneWidget);
      await _tap(
        tester,
        find.byKey(const ValueKey('split-how-quick-you-owed')),
      );
      expect(find.byType(SplitHow), findsNothing);
      expect(find.text('Paid by you · by exact amounts'), findsOneWidget);
      await _tap(tester, find.byType(SplitHowRow));
      await _tap(tester, find.byKey(const ValueKey('split-how-back')));
      expect(find.text('Paid by you · by exact amounts'), findsOneWidget);
      expect(find.text('Split ₹1,200 · Diya Gupta'), findsOneWidget);
    });

    shellTest('pinned line: equal, get back, owe, not in the split', (
      tester,
    ) async {
      await open(
        tester,
        args: const SplitNewArgs(
          paise: 120000,
          payee: 'Diya Gupta',
          groupId: flatId,
        ),
      );
      await tester.pumpAndSettle();
      expect(_pinnedLine('3 people · ₹400 each'), findsOneWidget);
      await _howStep(
        tester,
        tab: 1,
        amounts: {'me': '400', rohanId: '800', priyaId: '0'},
      );
      expect(_pinnedLine('You get back ₹800'), findsOneWidget);
      await _howStep(
        tester,
        payer: rohanId,
        tab: 1,
        amounts: {'me': '400', rohanId: '800'},
      );
      expect(_pinnedLine('You owe ₹400'), findsOneWidget);
      await _howStep(
        tester,
        tab: 1,
        amounts: {'me': '0', rohanId: '600', priyaId: '600'},
      );
      expect(_pinnedLine("You're not in this split"), findsOneWidget);
    });

    shellTest('a new amount that no longer adds up shows in the pinned line', (
      tester,
    ) async {
      await open(tester);
      await _tap(tester, _chip('Rohan Mehta'));
      await _howStep(tester, tab: 1, amounts: {'me': '600', rohanId: '600'});
      await _tap(tester, find.byKey(const ValueKey('split-edit-amount')));
      await _fill(tester, 'Amount (₹)', '900');
      expect(find.text('₹300 over'), findsOneWidget);
    });

    shellTest('a block error goes once the people change', (tester) async {
      await open(tester);
      await _tap(tester, find.text('Save split'));
      expect(
        find.text('Pick at least one person to split with.'),
        findsOneWidget,
      );
      await _tap(tester, _chip('Rohan Mehta'));
      expect(
        find.text('Pick at least one person to split with.'),
        findsNothing,
      );
      expect(_pinnedLine('2 people · ₹600 each'), findsOneWidget);
    });

    shellTest('the pinned line says 1 person for a split of one', (
      tester,
    ) async {
      await open(tester);
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, find.byType(SplitHowRow));
      await _tap(tester, find.byKey(const ValueKey('split-how-in-me')));
      await _tap(tester, find.byKey(const ValueKey('split-how-done')));
      expect(_pinnedLine('1 person · ₹1,200 each'), findsOneWidget);
    });

    shellTest('the mismatch shows once, in the pinned line, after Save', (
      tester,
    ) async {
      final api = await open(tester);
      await _tap(tester, _chip('Rohan Mehta'));
      await _howStep(tester, tab: 1, amounts: {'me': '600', rohanId: '600'});
      await _tap(tester, find.byKey(const ValueKey('split-edit-amount')));
      await _fill(tester, 'Amount (₹)', '900');
      await _tap(tester, find.text('Save split'));
      expect(find.text('₹300 over'), findsOneWidget);
      expect(posts(api), isEmpty);
    });

    shellTest('not_connected in the popup says only people changed, with the '
        'keyboard up at big text', (tester) async {
      final api = _api(
        posts: const [
          FakeReply(403, {'error': 'not_connected'}),
        ],
      );
      await openSplits(tester, api, size: const Size(320, 640), textScale: 1.5);
      showDialog<void>(
        context: _context(tester),
        builder: (context) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(viewInsets: const EdgeInsets.only(bottom: 300)),
          child: Material(
            type: MaterialType.transparency,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 640 * .9),
                child: SplitForm(
                  args: _popupArgs,
                  host: SplitFormHost.popup,
                  onDone: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, find.text('Save split'));
      expect(
        find.text('People changed. Check and save again.'),
        findsOneWidget,
      );
      expect(find.byType(NotConnectedNotice), findsNothing);
      expect(find.text('Save split').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    shellTest('the server part failing shows its notice in the sheet', (
      tester,
    ) async {
      final api = _api()
        ..reply('GET', '/v1/me', const [
          FakeReply(500, {'error': 'x'}),
        ]);
      await open(tester, api: api, keys: await keysWithKabir());
      expect(find.byType(ServerPartNotice), findsOneWidget);
      expect(find.byType(FincyBottomSheet), findsOneWidget);
    });

    shellTest('save sends a percent split', (tester) async {
      final api = await open(tester);
      await _tap(tester, _chip('Rohan Mehta'));
      await _howStep(tester, tab: 2, amounts: {'me': '25', rohanId: '75'});
      await _tap(tester, find.text('Save split'));
      expect(body(api)['payerUserId'], meId);
      expect((body(api)['shares']! as List).map((s) => (s as Map)['paise']), [
        30000,
        90000,
      ]);
    });

    shellTest('save sends another payer inside a group', (tester) async {
      final api = await open(
        tester,
        args: const SplitNewArgs(paise: 120000, groupId: flatId),
      );
      await _howStep(
        tester,
        payer: rohanId,
        tab: 1,
        amounts: {'me': '400', rohanId: '800', priyaId: '0'},
      );
      await _tap(tester, find.text('Save split'));
      expect(body(api)['payerUserId'], rohanId);
      expect(body(api)['groupId'], flatId);
      expect((body(api)['shares']! as List).map((s) => (s as Map)['userId']), [
        meId,
        rohanId,
      ]);
    });

    shellTest('save with my share 0 in a group leaves me out', (tester) async {
      final api = await open(
        tester,
        args: const SplitNewArgs(paise: 120000, groupId: flatId),
      );
      await _howStep(
        tester,
        payer: rohanId,
        tab: 1,
        amounts: {'me': '0', rohanId: '600', priyaId: '600'},
      );
      await _tap(tester, find.text('Save split'));
      expect((body(api)['shares']! as List).map((s) => (s as Map)['userId']), [
        rohanId,
        priyaId,
      ]);
    });

    shellTest('my share 0 without a group asks for a group', (tester) async {
      final api = await open(tester);
      await _tap(tester, _chip('Rohan Mehta'));
      await _howStep(
        tester,
        payer: rohanId,
        tab: 1,
        amounts: {'me': '0', rohanId: '1200'},
      );
      await _tap(tester, find.text('Save split'));
      expect(
        find.text("Pick a group to add a split you're not part of"),
        findsOneWidget,
      );
      expect(posts(api), isEmpty);
    });

    shellTest('saving with nobody picked says so and sends nothing', (
      tester,
    ) async {
      final api = await open(tester);
      await _tap(tester, find.text('Save split'));
      expect(
        find.text('Pick at least one person to split with.'),
        findsOneWidget,
      );
      expect(posts(api), isEmpty);
    });

    for (final reply in const [
      FakeReply(400, {'error': 'invalid_members'}),
      FakeReply(403, {'error': 'not_connected'}),
    ]) {
      shellTest(
        'a stale person makes save say people changed (${reply.status})',
        (tester) async {
          final keys = await keysWithKabir(owes: 0);
          final api = await open(
            tester,
            api: _api(posts: [reply]),
            keys: keys,
          );
          await _tap(tester, _chip('Rohan Mehta'));
          await _tap(tester, _chip('Kabir Shah'));
          final before = api.count('GET', '/v1/balances');
          await _tap(tester, find.text('Save split'));
          expect(
            find.text('People changed. Check and save again.'),
            findsOneWidget,
          );
          expect(api.count('GET', '/v1/balances'), greaterThan(before));
          final saved = jsonDecode(
            utf8.decode(keys.values['pending_people_$meId']!),
          );
          expect((saved as Map)['entries'], isEmpty);
        },
      );
    }

    shellTest('at text scale 1.5 on 320 dp the Save button stays visible '
        'with the keyboard up', (tester) async {
      await openSplits(
        tester,
        _api(),
        size: const Size(320, 640),
        textScale: 1.5,
      );
      showDialog<void>(
        context: _context(tester),
        builder: (context) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(viewInsets: const EdgeInsets.only(bottom: 300)),
          child: Material(
            type: MaterialType.transparency,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 640 * .9),
                child: SplitForm(
                  args: _popupArgs,
                  host: SplitFormHost.popup,
                  onDone: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _tap(tester, find.byKey(const ValueKey('split-edit-amount')));
      expect(find.text('Save split').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
