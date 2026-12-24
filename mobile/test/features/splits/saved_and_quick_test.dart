import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:fincy/features/splits/files_repository.dart';
import 'package:fincy/features/splits/photo_picker.dart';
import 'package:fincy/features/splits/split_detail_sheet.dart';
import 'package:fincy/features/splits/split_receipt.dart';
import 'package:fincy/features/splits/splits_page.dart';
import 'package:fincy/widgets/fincy_chip.dart';
import 'package:fincy/app/theme/frame_tokens.dart';
import 'package:fincy/features/splits/group_avatar.dart';
import 'package:fincy/features/splits/split_form.dart';
import 'package:fincy/widgets/cover_card.dart';
import 'package:fincy/widgets/fincy_bottom_sheet.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

class _Files extends FilesRepository {
  _Files() : super(ApiHarness(FakeApi()).client);

  var _n = 0;

  @override
  Future<String> upload(Uint8List jpeg, {required FileKind kind}) async =>
      'f${++_n}';

  @override
  Future<Uint8List> bytes(String id) async => _png;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _key(String key) => find.byKey(ValueKey(key));

/// The full-screen split with ₹100 shared with Rohan.
Future<void> _fill(WidgetTester tester) async {
  await tester.enterText(find.widgetWithText(TextField, 'Amount (₹)'), '100');
  await tester.pumpAndSettle();
  await _tap(tester, find.widgetWithText(FincyChip, 'Rohan Mehta'));
}

void main() {
  group('split saved', () {
    shellTest('shows the receipt, shares it and leaves on Done', (
      tester,
    ) async {
      final api = splitsApi()..reply('POST', '/v1/splits', const [splitSaved]);
      await openSplits(tester, api, location: '/split/new');
      await _fill(tester);
      await _tap(tester, find.text('Save split'));
      expect(find.text('Split saved'), findsOneWidget);
      expect(find.byType(SplitReceipt), findsOneWidget);
      expect(_key('saved-share'), findsOneWidget);
      await _tap(tester, _key('saved-done'));
      expect(find.byType(SplitsPage), findsOneWidget);
    });

    shellTest('View split opens the saved split', (tester) async {
      final api = splitsApi()..reply('POST', '/v1/splits', const [splitSaved]);
      await openSplits(tester, api, location: '/split/new');
      await _fill(tester);
      await _tap(tester, find.text('Save split'));
      await _tap(tester, _key('saved-view'));
      expect(find.byType(SplitDetailSheet), findsOneWidget);
      expect(find.byType(SplitReceipt), findsNothing);
    });
  });

  group('settle the whole balance', () {
    FakeApi api() => splitsApi()
      ..on('POST', '/v1/settlements', (_) => FakeReply(201, settlementJson()));

    shellTest('one tap records it, with Undo', (tester) async {
      final fake = api();
      await openSplits(tester, fake, location: '/settle/$rohanId');
      expect(find.text('Paid with several payments or cash'), findsOneWidget);
      await _tap(tester, _key('settle-quick'));
      final sent =
          fake.requests
                  .where(
                    (r) => r.method == 'POST' && r.path == '/v1/settlements',
                  )
                  .single
                  .body!
              as Map<String, Object?>;
      expect(sent['paise'], 124000);
      expect(sent.containsKey('note'), isFalse);
      expect(find.text('Undo'), findsOneWidget);
    });

    shellTest('several payments or cash leads into the steps', (tester) async {
      final fake = api();
      await openSplits(tester, fake, location: '/settle/$rohanId');
      await _tap(tester, _key('settle-next'));
      expect(_key('settle-how-cash'), findsOneWidget);
    });
  });

  group('photo viewer', () {
    shellTest('the form thumb opens it: make first, remove with Undo, add', (
      tester,
    ) async {
      final files = _Files();
      await openSplits(
        tester,
        splitsApi(),
        location: '/split/new',
        overrides: [
          filesRepositoryProvider.overrideWithValue(files),
          photoPickerProvider.overrideWithValue(
            (context, {required square}) async => _png,
          ),
        ],
      );
      await _tap(tester, _key('photo-add'));
      await _tap(tester, _key('photo-add'));
      await _tap(tester, _key('photo-open').last);
      expect(find.text('2 of 2'), findsOneWidget);
      await _tap(tester, _key('photo-make-first'));
      expect(find.text('First photo'), findsOneWidget);
      expect(find.text('1 of 2'), findsOneWidget);
      await _tap(tester, _key('photo-viewer-add'));
      expect(find.text('1 of 3'), findsOneWidget);
      await _tap(tester, _key('photo-viewer-remove'));
      expect(find.text('1 of 2'), findsOneWidget);
      await _tap(tester, find.text('Undo'));
      expect(find.text('1 of 3'), findsOneWidget);
    });
  });

  shellTest('the popup opens on its silk head, edge to edge, with no step '
      'tabs and a full width Next', (tester) async {
    await openSplits(tester, splitsApi());
    unawaited(
      showDialog<void>(
        context: tester.element(find.byType(Scaffold).first),
        builder: (_) => Dialog.fullscreen(
          child: SplitForm(
            args: const SplitNewArgs(paise: 64000, payee: 'Ramesh Kumar'),
            host: SplitFormHost.popup,
            onDone: (_) {},
            onOpenApp: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('split-step-who')), findsNothing);
    expect(find.text('Ramesh Kumar'), findsOneWidget);
    final sheet = tester.getRect(find.byType(FincyBottomSheet));
    final head = tester.getRect(find.byType(CoverCard));
    expect(head.left, lessThan(sheet.left + FrameTokens.sheetMargin));
    expect(head.right, greaterThan(sheet.right - FrameTokens.sheetMargin));
    final next = tester.getSize(find.widgetWithText(FincyButton, 'Next'));
    expect(next.width, greaterThan(300));
  });

  shellTest('a full silk cover stands 12 from the screen edge', (tester) async {
    await openSplits(tester, splitsApi(), location: '/group/$flatId');
    expect(tester.getRect(find.byType(GroupCover)).left, 12);
  });
}
