import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fincy/features/splits/person_grid.dart';
import 'package:fincy/features/splits/files_repository.dart';
import 'package:fincy/features/splits/group_avatar.dart' show fileBytesProvider;
import 'package:fincy/features/splits/photo_picker.dart';
import 'package:fincy/features/splits/split_photos_row.dart';
import 'package:fincy/features/splits/split_form.dart';
import 'package:fincy/features/splits/split_form_popup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../support/amount_field.dart';
import '../../support/split_steps.dart';
import '../../support/fake_api.dart';
import '../../support/pump_fincy.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

/// A 1x1 PNG, so a thumbnail has something to decode.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

/// Uploads answer `f1`, `f2` ...; [gate] holds them, [fail] refuses them.
class _FakeFiles extends FilesRepository {
  _FakeFiles() : super(ApiHarness(FakeApi()).client);

  Completer<void>? gate;
  bool fail = false;
  final kinds = <FileKind>[];
  var _n = 0;

  @override
  Future<String> upload(Uint8List jpeg, {required FileKind kind}) async {
    kinds.add(kind);
    await gate?.future;
    if (fail) throw StateError('upload failed');
    return 'f${++_n}';
  }

  @override
  Future<Uint8List> bytes(String id) async => _png;
}

class _Rig {
  final files = _FakeFiles();
  final squares = <bool>[];
  Uint8List picked = _png;

  List<Override> get overrides => [
    filesRepositoryProvider.overrideWithValue(files),
    photoPickerProvider.overrideWithValue((context, {required square}) async {
      squares.add(square);
      return picked;
    }),
  ];
}

const _post = '/v1/splits';

FakeApi _api() => splitsApi()..reply('POST', _post, const [splitSaved]);

Future<void> _tap(WidgetTester tester, Finder finder) =>
    tapPastPad(tester, finder);

Future<void> _fill(WidgetTester tester, String label, String value) async {
  if (label == 'Amount (₹)') return typeAmount(tester, value);
  await tester.enterText(find.widgetWithText(TextField, label), value);
  await tester.pumpAndSettle();
}

final _add = find.byKey(const ValueKey('photo-add'));

/// Amount 100 shared with Rohan, ready to Save.
Future<void> _fillSplit(WidgetTester tester) async {
  await _fill(tester, 'Amount (₹)', '100');
  await _tap(tester, find.widgetWithText(PersonGridTile, 'Rohan Mehta'));
}

Map<String, Object?> _splitBody(FakeApi api) =>
    api.requests.singleWhere((r) => r.path == _post).body!
        as Map<String, Object?>;

void main() {
  group('photos', () {
    shellTest('picked photo uploads and fileId is sent on save', (
      tester,
    ) async {
      final rig = _Rig();
      final api = _api();
      await openSplits(
        tester,
        api,
        location: '/split/new',
        overrides: rig.overrides,
      );
      await _fillSplit(tester);
      await _tap(tester, _add);
      expect(rig.files.kinds, [FileKind.splitPhoto]);
      expect(rig.squares, [false]);
      await _tap(tester, find.text('Save split'));
      expect(_splitBody(api)['fileIds'], ['f1']);
    });

    shellTest('save waits for in-flight upload', (tester) async {
      final rig = _Rig();
      rig.files.gate = Completer<void>();
      final api = _api();
      await openSplits(
        tester,
        api,
        location: '/split/new',
        overrides: rig.overrides,
      );
      await _fillSplit(tester);
      // The ring spins until the upload ends, so pump by hand.
      await tester.ensureVisible(_add);
      await tester.pumpAndSettle();
      await tester.tap(_add);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('Save split'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(api.count('POST', _post), 0);

      rig.files.gate!.complete();
      await tester.pumpAndSettle();
      expect(api.count('POST', _post), 1);
      expect(_splitBody(api)['fileIds'], ['f1']);
    });

    shellTest('failed upload blocks save with message', (tester) async {
      final rig = _Rig();
      rig.files.fail = true;
      final api = _api();
      await openSplits(
        tester,
        api,
        location: '/split/new',
        overrides: rig.overrides,
      );
      await _fillSplit(tester);
      await _tap(tester, _add);
      await _tap(tester, find.text('Save split'));
      expect(
        find.text("A photo didn't upload. Retry or remove it."),
        findsOneWidget,
      );
      expect(api.count('POST', _post), 0);

      // Retry works once the upload does.
      rig.files.fail = false;
      await _tap(tester, find.byKey(const ValueKey('photo-retry')));
      await _tap(tester, find.text('Save split'));
      expect(_splitBody(api)['fileIds'], ['f1']);
    });

    shellTest('fifth photo tile hidden', (tester) async {
      final rig = _Rig();
      await openSplits(
        tester,
        _api(),
        location: '/split/new',
        overrides: rig.overrides,
      );
      for (var i = 0; i < 4; i++) {
        expect(_add, findsOneWidget);
        await _tap(tester, _add);
      }
      expect(_add, findsNothing);
      expect(find.byKey(const ValueKey('photo-remove')), findsNWidgets(4));
      // Removing one brings the add tile back.
      await _tap(tester, find.byKey(const ValueKey('photo-remove')).first);
      expect(_add, findsOneWidget);
    });

    shellTest('the Undo offer goes when a photo is added', (tester) async {
      final rig = _Rig();
      await openSplits(
        tester,
        _api(),
        location: '/split/new',
        overrides: rig.overrides,
      );
      for (var i = 0; i < 4; i++) {
        await _tap(tester, _add);
      }
      await _tap(tester, find.byKey(const ValueKey('photo-remove')).first);
      expect(find.text('Undo'), findsOneWidget);
      await _tap(tester, _add);
      expect(find.text('Undo'), findsNothing);
    });

    shellTest('remove and retry taps do not overlap', (tester) async {
      final rig = _Rig();
      rig.files.fail = true;
      await openSplits(
        tester,
        _api(),
        location: '/split/new',
        overrides: rig.overrides,
      );
      await _tap(tester, _add);
      final remove = find.byKey(const ValueKey('photo-remove'));
      expect(tester.getSize(remove).shortestSide, greaterThanOrEqualTo(48));
      // The middle of the thumb retries; the corner removes.
      rig.files.fail = false;
      await _tap(tester, find.byKey(const ValueKey('photo-retry')));
      expect(find.byKey(const ValueKey('photo-retry')), findsNothing);
      expect(remove, findsOneWidget);
      await _tap(tester, remove);
      expect(remove, findsNothing);
      expect(_add, findsOneWidget);
    });

    shellTest('upload survives the how step', (tester) async {
      final rig = _Rig();
      rig.files.gate = Completer<void>();
      final api = _api();
      await openSplits(tester, api, overrides: rig.overrides);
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
      );
      await tester.pumpAndSettle();
      final people = find.byKey(const ValueKey('split-who-tab-1'));
      if (people.evaluate().isNotEmpty) await _tap(tester, people);
      await _tap(tester, find.widgetWithText(PersonGridTile, 'Rohan Mehta'));
      await splitToDetails(tester);
      await tester.ensureVisible(_add);
      await tester.pumpAndSettle();
      await tester.tap(_add);
      await tester.pump(const Duration(milliseconds: 50));
      // Into the How step (the photo row leaves) and back.
      await tester.tap(find.byType(SplitHowRow));
      await tester.pump(const Duration(milliseconds: 500));
      expect(_add, findsNothing);
      rig.files.gate!.complete();
      await tester.pumpAndSettle();
      await _tap(tester, find.byKey(const ValueKey('split-how-done')));
      expect(find.byKey(const ValueKey('photo-remove')), findsOneWidget);
      await _tap(tester, find.text('Save split'));
      expect(_splitBody(api)['fileIds'], ['f1']);
    });

    shellTest('group photo set from settings', (tester) async {
      final rig = _Rig();
      const group = '/v1/groups/$flatId';
      final api = splitsApi()
        ..on('PATCH', group, (_) => FakeReply(200, groupDetail()));
      await openSplits(
        tester,
        api,
        location: '/group/$flatId',
        overrides: rig.overrides,
      );
      await tester.tap(find.byTooltip('Group settings'));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Add photo'));
      expect(rig.files.kinds, [FileKind.groupPhoto]);
      expect(rig.squares, [true]);
      final patch = api.requests.singleWhere((r) => r.method == 'PATCH');
      expect(patch.body, {'photoFileId': 'f1'});
    });

    shellTest('new group with photo sends photoFileId', (tester) async {
      final rig = _Rig();
      final api = splitsApi(balances: [balance(rohanId, 'Rohan Mehta', 100)])
        ..on(
          'POST',
          '/v1/groups',
          (_) => const FakeReply(201, {
            'id': 'g-new',
            'name': 'Goa trip',
            'createdAt': '2026-12-06T00:00:00.000Z',
            'memberCount': 1,
          }),
        );
      await openSplits(
        tester,
        api,
        location: '/groups/new',
        overrides: rig.overrides,
      );
      await _fill(tester, 'Group name', 'Goa trip');
      // No photo yet: the cover shows the group's colour.
      expect(find.byIcon(Icons.photo_camera_outlined), findsOneWidget);
      expect(find.text('Change photo'), findsNothing);
      await _tap(tester, find.text('Add photo'));
      expect(rig.squares, [true]);
      expect(find.text('Change photo'), findsOneWidget);
      expect(find.text('Add photo'), findsNothing);
      expect(find.byKey(const ValueKey('group-photo')), findsOneWidget);
      await _tap(tester, find.text('Create group'));
      expect(api.requests.singleWhere((r) => r.method == 'POST').body, {
        'name': 'Goa trip',
        'memberUserIds': <String>[],
        'photoFileId': 'f1',
        'clientId': anything,
      });
    });

    shellTest('a group photo that will not upload says so', (tester) async {
      final rig = _Rig();
      rig.files.fail = true;
      final api = splitsApi(balances: [balance(rohanId, 'Rohan Mehta', 100)]);
      await openSplits(
        tester,
        api,
        location: '/groups/new',
        overrides: rig.overrides,
      );
      await _tap(tester, find.text('Add photo'));
      expect(
        find.text('Could not upload that photo. Try again.'),
        findsOneWidget,
      );
    });

    shellTest('a group photo the picker cannot open says so', (tester) async {
      final api = splitsApi();
      final overrides = [
        photoPickerProvider.overrideWithValue(
          (context, {required square}) async => throw StateError('no camera'),
        ),
      ];
      await openSplits(
        tester,
        api,
        location: '/groups/new',
        overrides: overrides,
      );
      await _tap(tester, find.text('Add photo'));
      expect(find.text('Could not open that photo.'), findsOneWidget);
    });

    shellTest('settings say the picker failed, not the connection', (
      tester,
    ) async {
      await openSplits(
        tester,
        splitsApi(),
        location: '/group/$flatId',
        overrides: [
          photoPickerProvider.overrideWithValue(
            (context, {required square}) async => throw StateError('no camera'),
          ),
        ],
      );
      await tester.tap(find.byTooltip('Group settings'));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Add photo'));
      expect(find.text('Could not open that photo.'), findsOneWidget);
    });

    shellTest('detail thumb opens viewer', (tester) async {
      final rig = _Rig();
      final split = {
        ...expense(),
        'occurredOn': '2026-12-05',
        'deleted': false,
        'fileIds': ['f9'],
      };
      final api = splitsApi()
        ..on('GET', '/v1/splits/e1', (_) => FakeReply(200, split));
      await openSplits(
        tester,
        api,
        location: '/group/$flatId',
        overrides: rig.overrides,
      );
      await tester.ensureVisible(find.text('BESCOM electricity'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('BESCOM electricity'));
      await tester.pumpAndSettle();
      expect(find.text('1 photo'), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsNothing);
      await _tap(tester, find.byKey(const ValueKey('photo-thumb-f9')));
      expect(find.byType(InteractiveViewer), findsOneWidget);
    });
  });

  group('photo widgets', () {
    final garbage = Uint8List.fromList([1, 2, 3]);

    Future<void> show(
      WidgetTester tester,
      Widget child,
      List<Override> overrides,
    ) => pumpFincy(
      tester,
      Scaffold(
        body: ProviderScope(overrides: overrides, child: child),
      ),
      settle: false,
    );

    Future<void> decode(WidgetTester tester) async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }

    testWidgets('a saved photo is a blank tile until it loads, and if it '
        'will not decode', (tester) async {
      final load = Completer<Uint8List>();
      final controller = SplitPhotosController(['f1']);
      addTearDown(controller.dispose);
      await show(tester, SplitPhotosRow(controller: controller), [
        fileBytesProvider('f1').overrideWith((ref) => load.future),
      ]);
      expect(find.byType(Image), findsNothing);
      load.complete(garbage);
      await tester.pump();
      expect(find.byType(Image), findsOneWidget);
      await decode(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a photo the picker cannot open says so', (tester) async {
      final controller = SplitPhotosController([]);
      addTearDown(controller.dispose);
      await show(tester, SplitPhotosRow(controller: controller), [
        filesRepositoryProvider.overrideWithValue(_FakeFiles()),
        photoPickerProvider.overrideWithValue(
          (context, {required square}) async => throw StateError('no camera'),
        ),
      ]);
      await tester.tap(_add);
      await tester.pump();
      expect(find.text('Could not open that photo.'), findsOneWidget);
      expect(controller.ids, isEmpty);
    });

    testWidgets('a read-only thumb that will not decode stays blank', (
      tester,
    ) async {
      await show(tester, const SplitPhotoStrip(fileIds: ['f1']), [
        fileBytesProvider('f1').overrideWith((ref) async => garbage),
      ]);
      await tester.pump();
      await decode(tester);
      expect(find.byType(Image), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a photo that will not load says so, not a spinner', (
      tester,
    ) async {
      var fail = true;
      await show(tester, const SplitPhotoStrip(fileIds: ['f1']), [
        fileBytesProvider('f1').overrideWith(
          (ref) async => fail ? throw StateError('offline') : _png,
        ),
      ]);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('photo-thumb-f1')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Try again'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      fail = false;
      await tester.tap(find.text('Try again'));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const ValueKey('photo-viewer')), findsOneWidget);
    });

    testWidgets('the full screen photo closes with its button', (tester) async {
      await show(tester, const SplitPhotoStrip(fileIds: ['f1']), [
        fileBytesProvider('f1').overrideWith((ref) async => _png),
      ]);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('photo-thumb-f1')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const ValueKey('photo-viewer')), findsOneWidget);
      await tester.tap(find.byTooltip('Close photo'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const ValueKey('photo-viewer')), findsNothing);
    });
  });

  // The thumbs above use a 1x1 picture, which would look like an empty viewer.
  shellTest('the viewer draws the photo, as large as it has room for', (
    tester,
  ) async {
    final rig = _Rig();
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawRect(
        const ui.Rect.fromLTWH(0, 0, 600, 800),
        ui.Paint()..color = const ui.Color(0xFF2E7D32),
      );
      final image = await recorder.endRecording().toImage(600, 800);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      rig.picked = data!.buffer.asUint8List();
    });
    await openSplits(
      tester,
      _api(),
      location: '/split/new',
      overrides: rig.overrides,
    );
    await _tap(tester, _add);
    await _tap(tester, find.byKey(const ValueKey('photo-open')));
    final viewer = find.byKey(const ValueKey('photo-viewer'));
    final shown = tester.widget<Image>(
      find.descendant(of: viewer, matching: find.byType(Image)),
    );
    await tester.runAsync(
      () => precacheImage(shown.image, tester.element(viewer)),
    );
    await tester.pumpAndSettle();
    final drawn = find.descendant(of: viewer, matching: find.byType(RawImage));
    expect(tester.widget<RawImage>(drawn).image, isNotNull);
    expect(tester.getSize(drawn).width, greaterThan(300));
  });
}
