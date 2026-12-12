import 'dart:io';
import 'dart:typed_data';

import 'package:fincy/features/splits/contact_picker.dart';
import 'package:fincy/features/splits/photo_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_native_contact_picker/model/contact.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

import '../../support/pump_fincy.dart';

Future<PickedContact?> _pick(Contact? contact) =>
    pickContactFromSystem(select: () async => contact);

/// Runs [pickPhoto] on a screen with a button, answers what the picker
/// plugin is told in [calls].
class _Photo {
  _Photo(this.tester);

  final WidgetTester tester;
  final calls = <({ImageSource source, double side, int quality})>[];
  Uint8List? result;
  var done = false;

  Future<void> open({required bool square, XFile? answer}) async {
    await pumpFincy(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await pickPhoto(
                context,
                square: square,
                pickImage: (source, {required side, required quality}) async {
                  calls.add((source: source, side: side, quality: quality));
                  return answer;
                },
              );
              done = true;
            },
            child: const Text('go'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
  }
}

void main() {
  group('contact picker', () {
    test('a contact keeps its name and trimmed numbers', () async {
      final picked = await _pick(
        Contact(
          fullName: '  Aditi Rao ',
          phoneNumbers: [' 98765 43210 ', '   ', '+91 99999 00000'],
        ),
      );
      expect(picked!.name, 'Aditi Rao');
      expect(picked.numbers, ['98765 43210', '+91 99999 00000']);
    });

    test('a nameless contact is called by its first number', () async {
      final picked = await _pick(
        Contact(phoneNumbers: ['98765 43210', '98765 43211']),
      );
      expect(picked!.name, '98765 43210');
    });

    test('a contact with no name and no numbers stays empty', () async {
      final picked = await _pick(Contact());
      expect(picked!.name, '');
      expect(picked.numbers, isEmpty);
    });

    test('backing out gives null', () async {
      expect(await _pick(null), isNull);
    });

    test('the provider is the system picker', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(
        container.read(contactPickerProvider),
        same(pickContactFromSystem),
      );
    });
  });

  group('photo picker', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('fincy_photo'));
    tearDown(() => dir.deleteSync(recursive: true));

    testWidgets('the provider is the system photo picker', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(photoPickerProvider), same(pickPhoto));
    });

    testWidgets('camera pick: bill size, bytes returned, copy deleted', (
      tester,
    ) async {
      final file = File('${dir.path}/a.jpg')..writeAsBytesSync([1, 2, 3]);
      final rig = _Photo(tester);
      await rig.open(square: false, answer: XFile(file.path));
      expect(find.text('Take photo'), findsOneWidget);
      expect(find.text('Choose from gallery'), findsOneWidget);
      await tester.tap(find.text('Take photo'));
      await tester.pumpAndSettle();
      // The file read is real I/O: give it time, then let the app go on.
      for (var i = 0; i < 100 && !rig.done; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      expect(rig.calls.single.source, ImageSource.camera);
      expect(rig.calls.single.side, 1600);
      expect(rig.calls.single.quality, 80);
      expect(rig.result, [1, 2, 3]);
      expect(file.existsSync(), isFalse);
    });

    testWidgets('gallery pick of a group picture is smaller', (tester) async {
      final rig = _Photo(tester);
      // Bytes with no file behind them: nothing to delete, still returned.
      await rig.open(
        square: true,
        answer: XFile.fromData(Uint8List.fromList([7, 8])),
      );
      await tester.tap(find.text('Choose from gallery'));
      await tester.pumpAndSettle();
      expect(rig.result, [7, 8]);
      expect(rig.calls.single.source, ImageSource.gallery);
      expect(rig.calls.single.side, 512);
    });

    testWidgets('closing the sheet or backing out of the photo gives null', (
      tester,
    ) async {
      final closed = _Photo(tester);
      await closed.open(square: false);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(closed.done, isTrue);
      expect(closed.result, isNull);
      expect(closed.calls, isEmpty);

      final backed = _Photo(tester);
      await backed.open(square: false);
      await tester.tap(find.text('Take photo'));
      await tester.pumpAndSettle();
      expect(backed.done, isTrue);
      expect(backed.result, isNull);
      expect(backed.calls, hasLength(1));
    });
  });
}
