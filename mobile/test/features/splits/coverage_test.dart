import 'dart:async';
import '../../support/split_pad.dart';
import 'package:fincy/features/splits/person_grid.dart';
import 'package:fincy/features/splits/settle_page.dart';
import 'dart:typed_data';

import 'package:fincy/app/catch_up.dart';
import 'package:fincy/features/splits/settlement_detail_sheet.dart';
import 'package:fincy/features/splits/share_text.dart';
import 'package:fincy/features/splits/split_drawer.dart';
import 'package:fincy/features/splits/split_how.dart';
import 'package:fincy/features/splits/split_plan.dart';
import 'package:fincy/features/splits/split_receipt.dart';
import 'package:fincy/features/splits/splits_models.dart';
import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/widgets/list_row.dart';
import '../../support/amount_field.dart';
import '../../support/pump_fincy.dart';
import '../../support/split_steps.dart';
import 'package:fincy/app/categories.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/splits/files_repository.dart';
import 'package:fincy/features/splits/photo_picker.dart';
import 'package:fincy/features/splits/new_group_page.dart';
import 'package:fincy/features/splits/group_settings_sheet.dart';
import 'package:fincy/features/splits/settle_payment_picker.dart';
import 'package:fincy/features/splits/settlement_link.dart';
import 'package:fincy/features/splits/split_detail_sheet.dart';
import 'package:fincy/features/splits/split_form.dart';
import 'package:fincy/features/splits/splits_repository.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:fincy/widgets/fincy_check.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/fake_api.dart';
import '../../support/settle_steps.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

const _group = '/v1/groups/$flatId';
const _broken = FakeReply(500, {'error': 'x'});

final _png = Uint8List.fromList(const [
  0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0, 0, 0, 0x0d, 0x49, 0x48,
  0x44, 0x52, 0, 0, 0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 0x1f, 0x15, 0xc4, 0x89,
  0, 0, 0, 0x0a, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9c, 0x63, 0, 1, 0, 0, 5, 0,
  1, 0x0d, 0x0a, 0x2d, 0xb4, 0, 0, 0, 0, 0x49, 0x45, 0x4e, 0x44, 0xae, 0x42,
  0x60, 0x82, //
]);

class _Files extends FilesRepository {
  _Files([this.gate]) : super(ApiHarness(FakeApi()).client);

  final Completer<void>? gate;

  @override
  Future<String> upload(Uint8List jpeg, {required FileKind kind}) async {
    await gate?.future;
    return 'g1';
  }

  @override
  Future<Uint8List> bytes(String id) async => _png;
}

Future<void> _tap(WidgetTester tester, Finder finder) =>
    tapPastPad(tester, finder);

Finder _key(String key) => find.byKey(ValueKey(key));

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

Future<void> _wait(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

FincyEngine _engine(WidgetTester tester) =>
    _container(tester).read(engineProvider);

Future<List<LedgerEntry>> _ledger(WidgetTester tester) async {
  await _wait(tester);
  return (await tester.runAsync(() => _engine(tester).watchLedger().first))!;
}

class _Pulls extends CatchUp {
  _Pulls(super.ref, this.log);

  final List<String> log;

  @override
  Future<void> pull() async {
    log.add('pull');
  }

  @override
  Future<HardRefreshResult> hardRefresh({
    void Function(HardRefreshResult)? onDecided,
  }) async {
    log.add('hard');
    onDecided?.call(HardRefreshResult.tooSoon);
    return HardRefreshResult.tooSoon;
  }
}

/// Hides the payments' links from the engine, so reading or writing one fails;
/// [broken] false puts them back.
Future<void> _breakLinks(WidgetTester tester, {bool broken = true}) async {
  const table = 'user_decisions';
  await tester.runAsync(
    () => _engine(tester).database.customStatement(
      broken
          ? 'ALTER TABLE $table RENAME TO ${table}_off'
          : 'ALTER TABLE ${table}_off RENAME TO $table',
    ),
  );
}

/// A [shellTest] with an engine: every write finishes before it closes.
void _engineTest(String name, Future<void> Function(WidgetTester) body) =>
    shellTest(name, (tester) async {
      try {
        await body(tester);
      } finally {
        if (find.byType(Scaffold).evaluate().isNotEmpty) {
          var done = false;
          unawaited(
            _engine(tester).reclassify().whenComplete(() => done = true),
          );
          for (var i = 0; i < 50 && !done; i++) {
            await _wait(tester);
          }
        }
      }
    });

Future<void> _openSettle(
  WidgetTester tester,
  FakeApi api, {
  String id = rohanId,
}) => openSplits(
  tester,
  api,
  location: '/settle/$id',
  messages: sampleMessages,
  clock: () => DateTime.utc(2026, 12, 12, 6),
);

FakeApi _settleApi() =>
    splitsApi()
      ..on('POST', '/v1/settlements', (_) => FakeReply(201, settlementJson()));

Map<String, Object?> _posted(FakeApi api) =>
    api.requests
            .lastWhere((r) => r.method == 'POST' && r.path == '/v1/settlements')
            .body!
        as Map<String, Object?>;

void _balances(WidgetTester tester, FakeApi api, List<Object?> balances) {
  api.on('GET', '/v1/balances', (_) => FakeReply(200, balances));
  invalidateSplitsData(_container(tester).invalidate);
}

/// Ticks the payment whose payee is [payee] in the open picker.
Future<void> _pick(WidgetTester tester, int id) async {
  await _tap(tester, _key('settle-pay-$id').first);
  await settleTap(tester, 'settle-pick-use');
}

Future<LedgerEntry> _payment(WidgetTester tester, String payee) async =>
    (await _ledger(tester)).firstWhere((e) => e.counterparty == payee);

void main() {
  group('settle up, the less travelled paths', () {
    shellTest(
      'a balance that turns around leaves the parts and their direction',
      (tester) async {
        final api = _settleApi();
        await _openSettle(tester, api);
        await settleTap(tester, 'settle-next');
        await settleTap(tester, 'settle-how-cash');
        _balances(tester, api, [balance(rohanId, 'Rohan Mehta', -5000)]);
        await tester.pumpAndSettle();
        expect(find.text('Rohan paid you'), findsOneWidget);
        expect(
          find.text('The balance changed: you now owe Rohan ₹50.'),
          findsOneWidget,
        );
        expect(_key('settle-part-0'), findsOneWidget);
      },
    );

    shellTest('an extra that stops being one leaves its step', (tester) async {
      final api = _settleApi();
      await _openSettle(tester, api);
      await settleType(tester, '2000');
      await settleTap(tester, 'settle-next');
      await settleTap(tester, 'settle-how-cash');
      await settleTap(tester, 'settle-next');
      expect(_key('settle-over-carry'), findsOneWidget);
      _balances(tester, api, [balance(rohanId, 'Rohan Mehta', 300000)]);
      await tester.pumpAndSettle();
      expect(_key('settle-over-carry'), findsNothing);
      expect(_key('settle-part-0'), findsOneWidget);
    });

    shellTest('someone gone from the balances is all square', (tester) async {
      final api = _settleApi();
      await _openSettle(tester, api);
      await settleTap(tester, 'settle-next');
      // Nothing anywhere knows them any more.
      const none = FakeReply(200, {'items': <Object?>[], 'nextBefore': null});
      api
        ..on('GET', '/v1/balances/breakdown', (_) => const FakeReply(200, []))
        ..on('GET', '/v1/people', (_) => const FakeReply(200, []))
        ..on('GET', '/v1/splits', (_) => none)
        ..on('GET', '/v1/settlements', (_) => none);
      _balances(tester, api, const []);
      await tester.pumpAndSettle();
      expect(
        find.text('The balance changed: you are all square now.'),
        findsOneWidget,
      );
      expect(_key('settle-how-cash'), findsOneWidget);
    });

    shellTest('cash added again edits the one cash part, and the rest adds '
        'to it', (tester) async {
      await _openSettle(tester, _settleApi());
      await settleTap(tester, 'settle-next');
      await settleTap(tester, 'settle-how-cash');
      await _tap(tester, find.text('Add cash'));
      expect(find.text('How much cash?'), findsOneWidget);
      await settleType(tester, '1000');
      await settleTap(tester, 'settle-part-save');
      expect(find.text('₹1,000'), findsWidgets);
      await _tap(tester, find.text('Add ₹240 as cash'));
      expect(_key('settle-part-1'), findsNothing);
      expect(find.text('₹1,240 in 1 part'), findsOneWidget);
    });

    shellTest('UPI and bank transfers added by hand are only written down', (
      tester,
    ) async {
      final api = _settleApi();
      await _openSettle(tester, api);
      await settleTap(tester, 'settle-next');
      await settleTap(tester, 'settle-how-mix');
      for (final (way, title, amount) in const [
        ('upi', 'How much by UPI?', '1000'),
        ('bank', 'How much by Bank transfer?', '240'),
      ]) {
        await settleTap(tester, 'settle-add-other');
        expect(
          find.text('Fincy only writes it down. No money moves.'),
          findsOneWidget,
        );
        await settleTap(tester, 'settle-other-$way');
        expect(find.text(title), findsOneWidget);
        expect(find.text('₹1,240 from Rohan'), findsOneWidget);
        await settleType(tester, amount);
        await settleTap(tester, 'settle-part-save');
      }
      expect(find.text('UPI, added by hand'), findsOneWidget);
      expect(find.text('Bank transfer, added by hand'), findsOneWidget);
      expect(find.text('Written down only'), findsNWidgets(2));
      await settleTap(tester, 'settle-next');
      await settleTap(tester, 'settle-record');
      expect(
        _posted(api)['note'],
        'UPI added by hand ₹1,000 · Bank transfer added by hand ₹240',
      );
    });

    shellTest('cash from the other ways is one cash part', (tester) async {
      await _openSettle(tester, _settleApi());
      await settleTap(tester, 'settle-next');
      await settleTap(tester, 'settle-how-mix');
      await settleTap(tester, 'settle-add-other');
      await settleTap(tester, 'settle-other-cash');
      expect(find.text('How much cash?'), findsOneWidget);
    });

    shellTest('the system back goes a step back', (tester) async {
      await _openSettle(tester, _settleApi());
      await settleTap(tester, 'settle-next');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_key('amount-total'), findsOneWidget);
      expect(_key('settle-how-cash'), findsNothing);
    });

    shellTest('the radio of an extra choice chooses it', (tester) async {
      await _openSettle(tester, _settleApi());
      await settleType(tester, '2000');
      await settleTap(tester, 'settle-next');
      await settleTap(tester, 'settle-how-cash');
      await settleTap(tester, 'settle-next');
      final radio = find.descendant(
        of: _key('settle-over-trim'),
        matching: find.byType(FincyCheck),
      );
      await _tap(tester, radio);
      expect(tester.widget<FincyCheck>(radio).value, isTrue);
    });

    shellTest('an undo that fails says where to delete it', (tester) async {
      final api = _settleApi()
        ..on('DELETE', '/v1/settlements/st1', (_) => _broken);
      await openSplits(tester, api, location: '/person/$rohanId');
      await _tap(tester, find.text('Settle up'));
      await settleTap(tester, 'settle-quick');
      await _tap(tester, find.text('Undo'));
      expect(
        find.text('Could not undo this. Delete it from the history.'),
        findsOneWidget,
      );
    });

    _engineTest('the rest of a payment can be filled in, and its day is '
        'marked', (tester) async {
      await _openSettle(tester, _settleApi(), id: priyaId);
      final chai = await _payment(tester, 'CHAI POINT');
      await settleTap(tester, 'settle-next');
      await settleTap(tester, 'settle-how-bank');
      await _pick(tester, chai.id);
      await settleTap(tester, 'settle-part-amount-0');
      await settleType(tester, '50');
      await _tap(tester, find.text('All, ₹120'));
      await settleTap(tester, 'settle-part-save');
      expect(find.text('₹120 in 1 part'), findsOneWidget);
      await settleTap(tester, 'settle-next');
      await settleTap(tester, 'settle-when');
      expect(
        find.bySemanticsLabel(RegExp('7.*the day you paid')),
        findsOneWidget,
      );
    });

    _engineTest('the picker filters by date and category, and clears', (
      tester,
    ) async {
      await _openSettle(tester, _settleApi(), id: priyaId);
      final chai = await _payment(tester, 'CHAI POINT');
      final big = await _payment(tester, 'BIGBASKET');
      await settleTap(tester, 'settle-next');
      await settleTap(tester, 'settle-how-bank');
      // Only the 7th: CHAI POINT's day.
      await settleTap(tester, 'settle-filter-date');
      await settleTap(tester, 'date-day-7');
      await settleTap(tester, 'date-done');
      expect(_key('settle-pay-${chai.id}'), findsOneWidget);
      expect(_key('settle-pay-${big.id}'), findsNothing);
      await settleTap(tester, 'settle-filter-date');
      expect(_key('settle-pay-${big.id}'), findsOneWidget);

      final label = categoryLabel(
        AppLocalizations.of(tester.element(find.byType(SettlePaymentPicker))),
        chai.pick,
      );
      await settleTap(tester, 'settle-filter-category');
      await _tap(tester, find.text(label).last);
      expect(_key('settle-pay-${chai.id}'), findsOneWidget);
      await settleTap(tester, 'settle-filter-category');
      await _tap(tester, find.text('Any category'));
      expect(_key('settle-pay-${big.id}'), findsOneWidget);
    });

    _engineTest('with cash already added the picker says so, and unticking '
        'goes back to the parts', (tester) async {
      await _openSettle(tester, _settleApi(), id: priyaId);
      final chai = await _payment(tester, 'CHAI POINT');
      await settleTap(tester, 'settle-next');
      await settleTap(tester, 'settle-how-cash');
      await _tap(tester, find.text('Add payment'));
      expect(
        find.text('₹350 is already added in other parts.'),
        findsOneWidget,
      );
      await _pick(tester, chai.id);
      await _tap(tester, find.text('Add payment'));
      final check = _key('settle-pay-${chai.id}').first;
      await _tap(tester, check);
      await _tap(tester, find.text('Back to the parts'));
      expect(_key('settle-part-1'), findsNothing);
    });

    _engineTest('a payment of the same amount is suggested as an exact match', (
      tester,
    ) async {
      final api = splitsApi(balances: [balance(rohanId, 'Chai Point', -12000)]);
      await _openSettle(tester, api);
      await _ledger(tester);
      await settleTap(tester, 'settle-next');
      await settleTap(tester, 'settle-how-bank');
      expect(find.textContaining('Exact match'), findsOneWidget);
      await settleClose(tester);
    });

    _engineTest('a payment to the person, of another amount, is suggested by '
        'name', (tester) async {
      final api = splitsApi(balances: [balance(rohanId, 'Chai Point', -5000)]);
      await _openSettle(tester, api);
      await _ledger(tester);
      await settleTap(tester, 'settle-next');
      await settleTap(tester, 'settle-how-bank');
      expect(find.textContaining('Same name'), findsOneWidget);
    });
  });

  group('overview and tab', () {
    Future<void> overview(
      WidgetTester tester,
      FakeApi api, {
      bool kabir = false,
    }) async {
      await openSplits(
        tester,
        api,
        keys: kabir ? await keysWithKabir() : null,
        location: Routes.splitsOverview,
      );
    }

    shellTest('a server that fails shows an error that retries', (
      tester,
    ) async {
      final api = splitsApi()
        ..reply('GET', '/v1/balances', const [
          _broken,
          FakeReply(200, <Object?>[]),
        ])
        ..reply('GET', '/v1/groups', const [
          _broken,
          FakeReply(200, <Object?>[]),
        ]);
      await overview(tester, api);
      await _tap(tester, find.text('Try again'));
      expect(find.text('Try again'), findsNothing);
      expect(api.count('GET', '/v1/balances'), 2);
    });

    shellTest('with the server down, the phone-only people show with a way to '
        'retry', (tester) async {
      final api = splitsApi()
        ..on('GET', '/v1/balances', (_) => _broken)
        ..on('GET', '/v1/groups', (_) => _broken)
        ..on('GET', '/v1/balances/breakdown', (_) => _broken);
      await overview(tester, api, kabir: true);
      expect(
        find.text('The list below has only people not on Fincy yet.'),
        findsOneWidget,
      );
      expect(balanceRow('Kabir Shah owes you ₹810'), findsOneWidget);
      final before = api.count('GET', '/v1/balances');
      await _tap(tester, find.text('Try again'));
      expect(api.count('GET', '/v1/balances'), greaterThan(before));
    });

    shellTest('Settle up on a row you owe opens the settle-up', (tester) async {
      await overview(tester, splitsApi());
      await _tap(tester, _key('overview-settle-$priyaId'));
      expect(find.text('You paid Priya'), findsOneWidget);
    });

    shellTest('a long name and a big amount keep Settle up under the row', (
      tester,
    ) async {
      const name = 'Venkataraghavan Subramanian Iyerx';
      await overview(
        tester,
        splitsApi(breakdown: [balance(priyaId, name, -123456789)]),
      );
      expect(tester.takeException(), isNull);
      final amount = find.text('₹12,34,567.89').last;
      expect(tester.widget<Text>(amount).maxLines, 1);
      final settle = tester.getRect(_key('overview-settle-$priyaId'));
      expect(settle.top, greaterThanOrEqualTo(tester.getRect(amount).bottom));
    });

    shellTest('no groups: the Groups part says what one is for', (
      tester,
    ) async {
      await overview(tester, splitsApi(groups: []));
      await _tap(tester, _key('splits-tab-1'));
      expect(
        find.text('Make a group for trips, flats or anything you share.'),
        findsOneWidget,
      );
    });

    shellTest('a group opens from its row, a person from the part under it', (
      tester,
    ) async {
      final api = splitsApi(
        breakdown: [
          {
            ...balance(priyaId, 'Priya Nair', -35000),
            'parts': [
              {'groupId': flatId, 'groupName': 'Flat 302', 'netPaise': -35000},
            ],
          },
        ],
      );
      await overview(tester, api);
      await _tap(tester, _key('splits-tab-1'));
      expect(find.text('You owe Priya Nair'), findsOneWidget);
      await _tap(tester, _key('overview-part-$flatId-$priyaId'));
      expect(find.text('Priya Nair'), findsWidgets);
      await _tap(tester, _key('splits-back'));
      await _tap(tester, _key('overview-group-$flatId'));
      expect(find.byTooltip('Group settings'), findsOneWidget);
    });

    shellTest('the header opens a new group', (tester) async {
      await openSplits(tester, splitsApi());
      await _tap(tester, _key('groups-new-action'));
      expect(find.byType(NewGroupPage), findsOneWidget);
    });

    shellTest('the asking card opens the settle-up and the history', (
      tester,
    ) async {
      await openSplits(tester, splitsApi());
      await _tap(tester, find.text('History').first);
      expect(find.text('Settle up'), findsWidgets);
      await _tap(tester, _key('splits-back'));
      await _tap(tester, find.text('Settle up').first);
      expect(_key('amount-total'), findsOneWidget);
    });

    shellTest('a failed breakdown retries from the tab', (tester) async {
      final api = splitsApi()
        ..on('GET', '/v1/balances/breakdown', (_) => _broken);
      await openSplits(tester, api);
      final before = api.count('GET', '/v1/balances/breakdown');
      await _tap(tester, find.text('Try again'));
      expect(api.count('GET', '/v1/balances/breakdown'), greaterThan(before));
    });

    shellTest('the empty tab offers an invite', (tester) async {
      await openSplits(tester, splitsApi(groups: [], balances: []));
      await _tap(tester, find.text('Invite friends'));
      expect(
        GoRouter.of(
          tester.element(find.byType(Scaffold).last),
        ).routerDelegate.currentConfiguration.last.matchedLocation,
        Routes.invite,
      );
    });
  });

  group('group page', () {
    Future<FakeApi> open(WidgetTester tester, {FakeApi? api}) async {
      final fake = api ?? splitsApi();
      await openSplits(
        tester,
        fake,
        location: '/group/$flatId',
        clock: () => DateTime.utc(2026, 12, 12, 6),
      );
      return fake;
    }

    shellTest('the date filter narrows by week, today and a picked range', (
      tester,
    ) async {
      await open(tester);
      Future<void> choose(String label) async {
        await _tap(tester, _key('group-filter-when'));
        await _tap(tester, find.text(label).last);
      }

      // The one split is a week before the 12th.
      await choose('Today');
      expect(find.text('BESCOM electricity'), findsNothing);
      expect(
        find.descendant(
          of: _key('group-filter-when'),
          matching: find.text('Today'),
        ),
        findsOneWidget,
      );
      await choose('Last 7 days');
      expect(find.text('Last 7 days'), findsOneWidget);
      await choose('Any date');
      expect(find.text('BESCOM electricity'), findsOneWidget);
      await choose('Pick dates');
      await settleTap(tester, 'date-day-4');
      await settleTap(tester, 'date-day-6');
      await settleTap(tester, 'date-done');
      expect(find.textContaining(' to '), findsOneWidget);
      expect(find.text('BESCOM electricity'), findsOneWidget);
    });

    shellTest('Anyone clears the payer', (tester) async {
      await open(tester);
      await _tap(tester, _key('group-filter-who'));
      await _tap(tester, find.text('Rohan Mehta').last);
      expect(find.text('BESCOM electricity'), findsNothing);
      await _tap(tester, _key('group-filter-who'));
      await _tap(tester, find.text('Anyone'));
      expect(find.text('BESCOM electricity'), findsOneWidget);
    });

    shellTest('Unsettled with everyone square says so', (tester) async {
      final detail = groupDetail()..['balances'] = <Object?>[];
      await open(tester, api: splitsApi(detail: detail));
      await _tap(tester, _key('group-filter-unsettled'));
      expect(find.text('Nothing is unsettled in this group.'), findsOneWidget);
    });

    shellTest('a search with older pages can look further back', (
      tester,
    ) async {
      Object page(String? note, String? next) => {
        'items': [if (note != null) expense(id: 'e9', note: note)],
        'nextBefore': next,
      };
      final api = splitsApi(detail: groupDetail()..['nextBefore'] = 'c1')
        ..reply('GET', '/v1/splits', [
          FakeReply(200, page(null, 'c2')),
          FakeReply(200, page('zzz bill', null)),
        ]);
      await open(tester, api: api);
      await tester.enterText(_key('group-search'), 'zzz');
      await tester.pumpAndSettle();
      final older = _key('group-search-older');
      expect(find.text('Search older splits'), findsOneWidget);
      for (var i = 0; i < 2 && older.evaluate().isNotEmpty; i++) {
        await _tap(tester, older);
      }
      expect(find.text('zzz bill'), findsOneWidget);
      expect(older, findsNothing);
    });

    shellTest('a member who cannot be removed for another reason says so', (
      tester,
    ) async {
      final api = splitsApi()
        ..on('DELETE', '$_group/members/$rohanId', (_) => _broken);
      await open(tester, api: api);
      await _tap(tester, find.byTooltip('Group settings'));
      await _tap(tester, find.byTooltip('Remove Rohan Mehta'));
      await _tap(
        tester,
        find.descendant(of: find.byType(Dialog), matching: find.text('Remove')),
      );
      expect(find.text('Check your connection and try again.'), findsOneWidget);
      await _tap(tester, find.byTooltip('Back'));
      expect(find.byType(GroupSettingsSheet), findsNothing);
    });
  });

  group('new group photo', () {
    shellTest('shows it uploading, and it can be removed', (tester) async {
      final gate = Completer<void>();
      final api = splitsApi();
      await openSplits(
        tester,
        api,
        location: Routes.groupNew,
        overrides: [
          filesRepositoryProvider.overrideWithValue(_Files(gate)),
          photoPickerProvider.overrideWithValue(
            (_, {required square}) async => _png,
          ),
        ],
      );
      await tester.tap(find.text('Add photo'));
      await tester.pump();
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Remove photo'));
      expect(find.text('Remove photo'), findsNothing);
      expect(find.text('Add photo'), findsOneWidget);
    });
  });

  group('person page', () {
    shellTest('the more sheet starts a split', (tester) async {
      await openSplits(tester, splitsApi(), location: '/person/$rohanId');
      await _tap(tester, _key('person-more'));
      await _tap(tester, _key('person-split'));
      expect(find.byType(SplitForm), findsOneWidget);
    });

    shellTest('a balance you owe is shared as yours to pay', (tester) async {
      final shared = <String>[];
      await openSplits(
        tester,
        splitsApi(),
        location: '/person/$priyaId',
        overrides: [
          inviteSharerProvider.overrideWithValue((t) async => shared.add(t)),
        ],
      );
      await _tap(tester, _key('person-more'));
      await _tap(tester, _key('person-share'));
      expect(shared.single, contains('I owe you'));
    });

    shellTest('the more sheet records a payment and shares the balance', (
      tester,
    ) async {
      final shared = <String>[];
      await openSplits(
        tester,
        splitsApi(),
        location: '/person/$rohanId',
        overrides: [
          inviteSharerProvider.overrideWithValue((t) async => shared.add(t)),
        ],
      );
      await _tap(tester, _key('person-more'));
      await _tap(tester, _key('person-share'));
      expect(shared.single, contains('our balance on Fincy'));
      expect(shared.single, contains('you owe me'));
      await _tap(tester, _key('person-more'));
      await _tap(tester, _key('person-record'));
      expect(find.byType(SettlePage), findsOneWidget);
    });
  });

  group('split detail', () {
    Map<String, Object?> split(Map<String, Object?> more) => {
      ...expense(),
      'occurredOn': '2026-12-05',
      'deleted': false,
      'fileIds': <Object?>[],
      ...more,
    };

    shellTest('an edit says who and when', (tester) async {
      final api = splitsApi()
        ..on(
          'GET',
          '/v1/splits/e1',
          (_) => FakeReply(
            200,
            split({
              'updatedBy': rohanId,
              'updatedAt': '2026-12-06T05:30:00.000Z',
            }),
          ),
        );
      await openSplits(tester, api, location: '/group/$flatId');
      await _tap(tester, find.text('BESCOM electricity'));
      expect(find.text('Edited by Rohan Mehta'), findsOneWidget);
      expect(find.textContaining('6 Dec 2026 · 11:00'), findsOneWidget);
    });
  });

  group('payment links that cannot be read or written', () {
    shellTest('a saved settle-up stands when its link cannot be written', (
      tester,
    ) async {
      final api = _settleApi();
      await _openSettle(tester, api, id: priyaId);
      final chai = await _payment(tester, 'CHAI POINT');
      await settleTap(tester, 'settle-next');
      await settleTap(tester, 'settle-how-bank');
      await _pick(tester, chai.id);
      await settleTap(tester, 'settle-next');
      await _breakLinks(tester);
      await settleTap(tester, 'settle-record');
      await _wait(tester);
      await tester.pumpAndSettle();
      expect(_posted(api)['paise'], 12000);
      expect(find.text('Settled with Priya'), findsOneWidget);
      await _breakLinks(tester, broken: false);
    });

    shellTest('a failed read of the payments is not tried again by itself', (
      tester,
    ) async {
      await openSplits(tester, splitsApi(), messages: sampleMessages);
      await _ledger(tester);
      final container = _container(tester);
      await _breakLinks(tester);
      final shown = container.listen(settlementPartsProvider('st1'), (_, _) {});
      await _wait(tester);
      await _breakLinks(tester, broken: false);
      await _wait(tester);
      expect(shown.read().hasError, isTrue);
      shown.close();
    });
  });

  group('the payment picker', () {
    shellTest('the same amount to someone else is an exact match', (
      tester,
    ) async {
      await _openSettle(
        tester,
        splitsApi(balances: [balance(priyaId, 'Priya Nair', -12000)]),
        id: priyaId,
      );
      await _ledger(tester);
      await settleTap(tester, 'settle-next');
      await settleTap(tester, 'settle-how-bank');
      expect(find.textContaining('Exact match'), findsOneWidget);
      await settleClose(tester);
    });
  });

  group('a divided settle-up', () {
    shellTest('payments cannot be picked again when the whole will not load', (
      tester,
    ) async {
      final api = splitsApi()..on('GET', '/v1/settlements/su1', (_) => _broken);
      await openSplits(
        tester,
        api,
        messages: sampleMessages,
        clock: () => DateTime.utc(2026, 12, 12, 6),
      );
      await _ledger(tester);
      unawaited(
        showSettlementDetail(
          tester.element(find.byType(Scaffold).first),
          Settlement.fromJson({...settlementJson(), 'settleUpId': 'su1'}),
          (_) => 'Rohan Mehta',
        ),
      );
      await tester.pumpAndSettle();
      await _wait(tester);
      await _tap(tester, _key('settle-detail-link'));
      expect(
        find.text('Could not open this settle-up. Try again.'),
        findsOneWidget,
      );
    });
  });

  group('split form', () {
    Future<void> fill(WidgetTester tester) async {
      await typeAmount(tester, '100');
      await tester.pumpAndSettle();
      await _tap(tester, find.widgetWithText(PersonGridTile, 'Rohan Mehta'));
    }

    FakeApi step(String step, [int today = 3]) => splitsApi()
      ..on(
        'GET',
        '/v1/splits/allowance',
        (_) => FakeReply(200, {'step': step, 'splitsToday': today}),
      )
      ..on(
        'POST',
        '/v1/splits/ticket',
        (_) => const FakeReply(200, {'ticket': 'tk-1'}),
      );

    shellTest('a saved split can be shared from its receipt, which follows a '
        'theme change', (tester) async {
      final shared = <String>[];
      final api = splitsApi()..reply('POST', '/v1/splits', const [splitSaved]);
      await openSplits(
        tester,
        api,
        location: '/split/new',
        overrides: [
          inviteSharerProvider.overrideWithValue((t) async => shared.add(t)),
        ],
      );
      await fill(tester);
      await _tap(tester, find.text('Save split'));
      await _tap(tester, _key('saved-share'));
      expect(shared.single, contains('₹'));
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pumpAndSettle();
      final receipt = find.byType(SplitReceipt);
      final context = tester.element(receipt);
      expect(Theme.of(context).brightness, Brightness.light);
      // The receipt's torn edge: its notches take the page's colour.
      expect(
        find.descendant(
          of: receipt,
          matching: find.byWidgetPredicate(
            (w) =>
                w is CustomPaint &&
                '${w.painter.runtimeType}' == '_Perforation',
          ),
        ),
        paints..circle(color: context.fincyColors.surface),
      );
    });

    shellTest('View split on the drawer receipt opens it', (tester) async {
      final api = splitsApi()..reply('POST', '/v1/splits', const [splitSaved]);
      await openSplits(tester, api);
      unawaited(
        showSplitDrawer(
          tester.element(find.byType(Scaffold).first),
          const SplitNewArgs(paise: 120000),
        ),
      );
      await tester.pumpAndSettle();
      await _tap(tester, find.widgetWithText(PersonGridTile, 'Rohan Mehta'));
      await splitToDetails(tester);
      await _tap(tester, find.text('Save split'));
      await _tap(tester, _key('saved-view'));
      expect(find.byType(SplitDetailSheet), findsOneWidget);
      expect(find.byType(SplitReceipt), findsNothing);
    });

    shellTest('the wait in the drawer says a payment is chosen next', (
      tester,
    ) async {
      await openSplits(tester, step('wait'));
      unawaited(
        showSplitDrawer(
          tester.element(find.byType(Scaffold).first),
          const SplitNewArgs(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Then you choose the payment'), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      expect(find.text('Choose a payment'), findsOneWidget);
    });

    shellTest('Premium from the limit page opens the paywall', (tester) async {
      await openSplits(tester, step('limit', 5), location: '/split/new');
      await _tap(tester, find.text('See Premium'));
      expect(
        GoRouter.of(
          tester.element(find.byType(Scaffold).last),
        ).routerDelegate.currentConfiguration.last.matchedLocation,
        Routes.paywall,
      );
    });

    shellTest('Premium from the popup limit goes to the app', (tester) async {
      final opened = <String>[];
      await openSplits(tester, step('limit', 5));
      unawaited(
        showDialog<void>(
          context: tester.element(find.byType(Scaffold).first),
          builder: (_) => Dialog.fullscreen(
            child: SplitForm(
              args: const SplitNewArgs(paise: 120000),
              host: SplitFormHost.popup,
              onDone: (_) {},
              onOpenApp: opened.add,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _tap(tester, find.text('See Premium'));
      expect(opened, [Routes.paywall]);
    });

    shellTest(
      'in the popup a group can be let go, and a search can find none',
      (tester) async {
        await openSplits(tester, splitsApi());
        unawaited(
          showDialog<void>(
            context: tester.element(find.byType(Scaffold).first),
            builder: (_) => Dialog.fullscreen(
              child: SplitForm(
                args: const SplitNewArgs(paise: 120000),
                host: SplitFormHost.popup,
                onDone: (_) {},
                onOpenApp: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final row = find.byKey(const ValueKey('split-group-$flatId'));
        bool picked() => tester.widget<ListRow>(row).selected == true;
        await _tap(tester, row);
        expect(picked(), isTrue);
        await _tap(tester, row);
        expect(picked(), isFalse);
        await tester.enterText(_key('split-search-groups'), 'zzz');
        await tester.pumpAndSettle();
        expect(row, findsNothing);
        expect(find.text('No match'), findsOneWidget);
      },
    );

    shellTest('the calculator on the amount clears the error', (tester) async {
      await openSplits(tester, splitsApi(), location: '/split/new');
      await _tap(tester, find.widgetWithText(PersonGridTile, 'Rohan Mehta'));
      await _tap(tester, find.text('Save split'));
      const error = 'Enter the bill amount first.';
      expect(find.textContaining(error), findsOneWidget);
      await _tap(tester, _key('split-amount'));
      await _tap(tester, _key('amount-key-5'));
      await _tap(tester, find.text('Done'));
      expect(find.textContaining(error), findsNothing);
    });
  });

  group('overview pulls', () {
    shellTest('a short pull reads again, a deep one re-reads all', (
      tester,
    ) async {
      final api = splitsApi();
      final catchUp = <String>[];
      await openSplits(
        tester,
        api,
        location: Routes.splitsOverview,
        overrides: [
          catchUpProvider.overrideWith((ref) => _Pulls(ref, catchUp)),
        ],
      );
      Future<void> pull(double dy) async {
        final g = await tester.startGesture(const Offset(195, 300));
        for (var moved = 0.0; moved < dy; moved += 10) {
          await g.moveBy(const Offset(0, 10));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await g.up();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
      }

      final before = api.count('GET', '/v1/balances');
      await pull(130);
      expect(catchUp, ['pull']);
      expect(api.count('GET', '/v1/balances'), before + 1);
      await pull(320);
      expect(catchUp, ['pull', 'hard']);
    });

    shellTest('phone-only people show while the server is still being read', (
      tester,
    ) async {
      final api = splitsApi()..gate = Completer<void>().future;
      await openSplits(
        tester,
        api,
        keys: await keysWithKabir(),
        location: Routes.splitsOverview,
      );
      await tester.pump();
      expect(balanceRow('Kabir Shah owes you ₹810'), findsOneWidget);
      expect(find.text('Loading your splits'), findsOneWidget);
      await tester.pump(const Duration(seconds: 30));
    });
  });

  group('split detail photos', () {
    Future<void> open(WidgetTester tester, {bool animate = true}) async {
      final api = splitsApi()
        ..on(
          'GET',
          '/v1/splits/e1',
          (_) => FakeReply(200, {
            ...expense(),
            'occurredOn': '2026-12-05',
            'deleted': false,
            'fileIds': ['f1', 'f2', 'f3'],
          }),
        );
      await openSplits(
        tester,
        api,
        location: '/group/$flatId',
        overrides: [filesRepositoryProvider.overrideWithValue(_Files())],
      );
      // openSplits turns animations off; this turns them back.
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: !animate);
      await _tap(tester, find.text('BESCOM electricity'));
      await _wait(tester);
      // The second small photo, under the large one.
      await _tap(tester, find.byType(Image).at(1));
      await _wait(tester);
      expect(find.text('2 of 3'), findsOneWidget);
    }

    for (final animate in [true, false]) {
      shellTest('a thumb in the strip shows its photo, '
          '${animate ? 'sliding' : 'with animations off'}', (tester) async {
        await open(tester, animate: animate);
        await _tap(tester, _key('photo-strip-2'));
        await _wait(tester);
        expect(find.text('3 of 3'), findsOneWidget);
      });
    }

    shellTest('a double tap zooms and holds the page still until zoomed out', (
      tester,
    ) async {
      await open(tester);
      final viewer = _key('photo-viewer');
      double scale() => tester
          .widget<InteractiveViewer>(viewer)
          .transformationController!
          .value
          .getMaxScaleOnAxis();
      bool held() =>
          tester.widget<PageView>(find.byType(PageView)).physics
              is NeverScrollableScrollPhysics;
      Future<void> doubleTap() async {
        await tester.tap(viewer);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(viewer);
        await tester.pumpAndSettle();
      }

      await doubleTap();
      expect(scale(), 2.5);
      expect(held(), isTrue);
      await doubleTap();
      expect(scale(), 1);
      expect(held(), isFalse);
      // Zoomed, a drag pans the photo and the page stays.
      await doubleTap();
      await tester.drag(viewer, const Offset(-200, 0));
      await tester.pumpAndSettle();
      expect(find.text('2 of 3'), findsOneWidget);
      expect(held(), isTrue);
    });
  });

  group('how to split, the pad', () {
    Future<void> how(WidgetTester tester) async {
      await pumpFincy(
        tester,
        Scaffold(
          body: SplitHow(
            total: 30000,
            people: const [
              SplitHowPerson(id: 'me', name: 'You', onFincy: true),
              SplitHowPerson(id: 'a', name: 'Asha', onFincy: true),
            ],
            plan: const SplitPlan(),
            onDone: (_) {},
            onBack: () {},
          ),
        ),
        settle: false,
        disableAnimations: true,
      );
      await tester.pump();
    }

    final pad = _key('split-pad-done');

    shellTest('Equal closes it, another way keeps it, back closes it', (
      tester,
    ) async {
      await how(tester);
      // A way that is typed in opens the pad by itself.
      await showWays(tester);
      await _tap(tester, _key('split-how-tab-1'));
      expect(pad, findsOneWidget);
      await showWays(tester);
      await _tap(tester, _key('split-how-tab-2'));
      expect(pad, findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(pad, findsNothing);
      await _tap(tester, _key('split-how-amount-a'));
      await showWays(tester);
      await _tap(tester, _key('split-how-tab-0'));
      expect(pad, findsNothing);
    });
  });

  group('a person not on Fincy', () {
    shellTest('keeps a dashed ring in the new theme too', (tester) async {
      final detail = groupDetail()
        ..['pendingInvites'] = [
          {'inviteId': 'i1', 'userId': 'u9', 'name': 'Zoya'},
        ];
      await openSplits(
        tester,
        splitsApi(detail: detail),
        location: '/group/$flatId',
      );
      await _tap(tester, find.text('Balances'));
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pumpAndSettle();
      final ring = find.descendant(
        of: find.byKey(const ValueKey('invited-u9')),
        matching: find.byWidgetPredicate(
          (w) =>
              w is CustomPaint && '${w.painter.runtimeType}' == '_DashedRing',
        ),
      );
      final context = tester.element(ring);
      expect(Theme.of(context).brightness, Brightness.light);
      expect(ring, paints..arc(color: context.fincyColors.rgLine));
    });
  });
}
