import 'package:fincy/app/user_name.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/splits/share_text.dart';
import 'package:fincy/features/splits/split_detail_sheet.dart';
import 'package:fincy/features/splits/split_form.dart';
import 'package:fincy/features/splits/split_receipt.dart';
import 'package:fincy/widgets/states.dart';
import 'package:fincy_engine/fincy_engine.dart'
    show FincyEngine, IncomingSms, Paise;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

const _one = '/v1/splits/e1';

Map<String, Object?> _split({
  bool deleted = false,
  String? updatedBy,
  String createdBy = meId,
}) => {
  ...expense(),
  'createdBy': createdBy,
  'updatedBy': updatedBy,
  'occurredOn': '2026-12-05',
  'deleted': deleted,
  'deletedBy': deleted ? rohanId : null,
  'fileIds': <Object?>[],
};

FakeApi _api(Map<String, Object?> split) => splitsApi()
  ..on('GET', _one, (_) => FakeReply(200, split))
  ..on('DELETE', _one, (_) => const FakeReply(204, null));

FincyEngine _engine(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(Scaffold).first),
).read(engineProvider);

Future<void> _open(
  WidgetTester tester,
  FakeApi api, {
  List<IncomingSms> messages = const [],
}) async {
  await openSplits(tester, api, location: '/group/$flatId', messages: messages);
  await tester.ensureVisible(find.text('BESCOM electricity'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('BESCOM electricity'));
  await tester.pumpAndSettle();
}

void main() {
  group('split detail', () {
    shellTest('detail shows Added by and Edit opens drawer prefilled', (
      tester,
    ) async {
      await _open(tester, _api(_split(updatedBy: rohanId)));
      expect(find.byType(SplitDetailSheet), findsOneWidget);
      expect(find.text('Added by you · 5 Dec 2026'), findsOneWidget);
      expect(find.text('Edited by Rohan Mehta'), findsOneWidget);
      expect(find.textContaining('Paid by you'), findsOneWidget);
      // On the sheet and, behind it, as the group's day heading.
      expect(find.text('Flat 302 · 5 Dec 2026'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('detail-edit')));
      await tester.pumpAndSettle();
      expect(find.byType(SplitForm), findsOneWidget);
      expect(find.text('Edit split'), findsOneWidget);
      expect(
        tester.widget<SplitForm>(find.byType(SplitForm)).editing?.id,
        'e1',
      );
    });

    shellTest('delete from detail calls deleteSplit and clears share', (
      tester,
    ) async {
      final api = _api(_split());
      await _open(
        tester,
        api,
        messages: [
          fixtureSms('icici_upi_debit', receivedAt: DateTime.utc(2026, 12, 8)),
        ],
      );
      final engine = _engine(tester);
      final entry = (await tester.runAsync(
        () => engine.watchLedger().first,
      ))!.single;
      await tester.runAsync(
        () => engine.setSplitShare(entry.id, splitId: 'e1', myShare: Paise(1)),
      );
      expect(await tester.runAsync(() => engine.txnForSplit('e1')), entry.id);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(api.count('DELETE', _one), 0);
      await tester.tap(
        find.descendant(of: find.byType(Dialog), matching: find.text('Delete')),
      );
      await tester.pumpAndSettle();
      expect(api.count('DELETE', _one), 1);
      expect(find.byType(SplitDetailSheet), findsNothing);
      expect(await tester.runAsync(() => engine.txnForSplit('e1')), isNull);
    });

    shellTest('saving an unchanged edit sends nothing and reads again', (
      tester,
    ) async {
      final api = _api(_split())
        ..on('PATCH', _one, (_) => FakeReply(200, _split()));
      await _open(tester, api);
      final reads = api.count('GET', _one);
      final lists = api.count('GET', '/v1/people');
      await tester.tap(find.byKey(const ValueKey('detail-edit')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save split'));
      await tester.pumpAndSettle();
      expect(api.count('PATCH', _one), 0);
      expect(api.count('GET', _one), greaterThan(reads));
      expect(api.count('GET', '/v1/people'), greaterThan(lists));
      expect(find.byType(SplitDetailSheet), findsOneWidget);
    });

    for (final deleted in [true, false]) {
      shellTest(
        deleted
            ? "another member's delete clears my share on open"
            : "another member's edit updates my share on open",
        (tester) async {
          final api = _api({
            ..._split(deleted: deleted),
            'paise': 100,
            'shares': [
              {'userId': meId, 'paise': 40},
              {'userId': rohanId, 'paise': 60},
            ],
          });
          await _open(
            tester,
            api,
            messages: [
              fixtureSms(
                'icici_upi_debit',
                receivedAt: DateTime.utc(2026, 12, 8),
              ),
            ],
          );
          final engine = _engine(tester);
          final entry = (await tester.runAsync(
            () => engine.watchLedger().first,
          ))!.single;
          // Set before the other member's change, on this device.
          await tester.runAsync(
            () => engine.setSplitShare(
              entry.id,
              splitId: 'e1',
              myShare: Paise(1),
            ),
          );
          // Reading the split again (as opening it does): the share follows it.
          ProviderScope.containerOf(
            tester.element(find.byType(SplitDetailSheet)),
          ).invalidate(splitDetailProvider('e1'));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          await tester.pumpAndSettle();
          final after = (await tester.runAsync(
            () => engine.watchLedger().first,
          ))!.single;
          expect(after.myShare, deleted ? isNull : Paise(40));
          expect(
            await tester.runAsync(() => engine.txnForSplit('e1')),
            deleted ? isNull : entry.id,
          );
        },
      );
    }

    shellTest('a failed delete keeps the sheet and says so', (tester) async {
      final api = _api(_split())
        ..on('DELETE', _one, (_) => const FakeReply(500, {'error': 'boom'}));
      await _open(tester, api);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: find.byType(Dialog), matching: find.text('Delete')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SplitDetailSheet), findsOneWidget);
      expect(find.text('Check your connection and try again.'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);
    });

    shellTest('a split that will not load offers a retry', (tester) async {
      final api = _api(_split());
      var fail = true;
      api.on(
        'GET',
        _one,
        (_) => fail
            ? const FakeReply(500, {'error': 'boom'})
            : FakeReply(200, _split()),
      );
      await openSplits(tester, api, location: '/group/$flatId');
      await tester.ensureVisible(find.text('BESCOM electricity'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('BESCOM electricity'));
      await tester.pumpAndSettle();
      expect(find.byType(ErrorState), findsOneWidget);
      fail = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.byType(ErrorState), findsNothing);
      expect(find.textContaining('Paid by you'), findsOneWidget);
    });

    shellTest('an unknown adder shows as Someone', (tester) async {
      await _open(tester, _api(_split(createdBy: 'ghost')));
      expect(find.text('Added by Someone · 5 Dec 2026'), findsOneWidget);
    });

    shellTest('deleted split shows Deleted by and no actions', (tester) async {
      await _open(tester, _api(_split(deleted: true)));
      expect(find.text('Deleted by Rohan Mehta'), findsOneWidget);
      expect(find.byKey(const ValueKey('detail-edit')), findsNothing);
      expect(find.byKey(const ValueKey('detail-share')), findsNothing);
      expect(find.text('Delete'), findsNothing);
    });

    for (final dark in [true, false]) {
      shellTest('fits 320x568 at 2.0 text scale (dark: $dark)', (tester) async {
        await openSplits(
          tester,
          _api(_split()),
          location: '/group/$flatId',
          dark: dark,
          textScale: 2,
          size: const Size(320, 568),
        );
        await tester.ensureVisible(find.text('BESCOM electricity'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('BESCOM electricity'));
        await tester.pumpAndSettle();
        expect(find.byType(SplitShares), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    shellTest('the receipt shows who paid, each share and the total', (
      tester,
    ) async {
      await _open(tester, _api(_split()));
      expect(find.text('BESCOM electricity'), findsWidgets);
      Finder inReceipt(String text) => find.descendant(
        of: find.byType(SplitShares),
        matching: find.text(text),
      );
      expect(
        find.descendant(
          of: find.byType(SplitHead),
          matching: find.text('₹3,240'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Paid by you'), findsOneWidget);
      expect(inReceipt('You'), findsOneWidget);
      expect(inReceipt('Rohan Mehta'), findsOneWidget);
      expect(inReceipt('₹1,620'), findsNWidgets(2));
      expect(find.text('Owes you'), findsOneWidget);
      expect(find.text('History'), findsOneWidget);
      expect(find.byKey(const ValueKey('detail-edit')), findsOneWidget);
      expect(find.byKey(const ValueKey('detail-share')), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);
    });

    shellTest('a share with paise shows whole rupees', (tester) async {
      await _open(
        tester,
        _api({
          ..._split(),
          'paise': 10001,
          'shares': [
            {'userId': meId, 'paise': 5001},
            {'userId': rohanId, 'paise': 5000},
          ],
        }),
      );
      expect(find.text('₹100'), findsWidgets);
      expect(find.text('₹50'), findsNWidgets(2));
      expect(find.textContaining('.01'), findsNothing);
    });

    shellTest('Share sends a text summary to the share sheet', (tester) async {
      final shared = <String>[];
      await openSplits(
        tester,
        _api(_split()),
        location: '/group/$flatId',
        overrides: [
          inviteSharerProvider.overrideWithValue((t) async => shared.add(t)),
        ],
      );
      await tester.ensureVisible(find.text('BESCOM electricity'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('BESCOM electricity'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('detail-share')));
      await tester.pumpAndSettle();
      expect(shared, [
        'BESCOM electricity, ₹3,240. Paid by me on 5 Dec 2026.\n'
            'Me: ₹1,620\nRohan Mehta: ₹1,620',
      ]);
    });

    shellTest('the shared text names the user', (tester) async {
      final shared = <String>[];
      await openSplits(
        tester,
        _api(_split()),
        location: '/group/$flatId',
        overrides: [
          inviteSharerProvider.overrideWithValue((t) async => shared.add(t)),
          userNameProvider.overrideWithValue('Asha'),
        ],
      );
      await tester.ensureVisible(find.text('BESCOM electricity'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('BESCOM electricity'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('detail-share')));
      await tester.pumpAndSettle();
      expect(shared, [
        'BESCOM electricity, ₹3,240. Paid by Asha on 5 Dec 2026.\n'
            'Asha: ₹1,620\nRohan Mehta: ₹1,620',
      ]);
    });

    shellTest('a share sheet that will not open says so', (tester) async {
      await openSplits(
        tester,
        _api(_split()),
        location: '/group/$flatId',
        overrides: [
          inviteSharerProvider.overrideWithValue(
            (t) async => throw StateError('no share sheet'),
          ),
        ],
      );
      await tester.ensureVisible(find.text('BESCOM electricity'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('BESCOM electricity'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('detail-share')));
      await tester.pumpAndSettle();
      expect(find.text('Could not open that app.'), findsOneWidget);
    });
  });
}
