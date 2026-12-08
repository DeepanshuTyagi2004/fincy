import 'dart:async';
import 'dart:io';

import 'package:fincy/features/scan/mobile_scanner_camera.dart';
import 'package:fincy/features/scan/scan_camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import '../support/pump_fincy.dart';

/// The plugin's platform interface, faked: no camera is touched.
class _FakeScanner extends MobileScannerPlatform
    with MockPlatformInterfaceMixin {
  final barcodes = StreamController<BarcodeCapture?>.broadcast();
  final torch = StreamController<TorchState>.broadcast();
  final zoom = StreamController<double>.broadcast();
  Object? startError;
  bool failAnalyze = false;
  BarcodeCapture? analyzed;
  String? analyzedPath;
  int toggles = 0;

  @override
  Stream<BarcodeCapture?> get barcodesStream => barcodes.stream;

  @override
  Stream<TorchState> get torchStateStream => torch.stream;

  @override
  Stream<double> get zoomScaleStateStream => zoom.stream;

  @override
  Future<MobileScannerViewAttributes> start(StartOptions startOptions) async {
    final error = startError;
    if (error != null) throw error;
    return const MobileScannerViewAttributes(
      cameraDirection: CameraFacing.back,
      currentTorchMode: TorchState.off,
      size: Size(1, 1),
    );
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> dispose() async {}

  @override
  Future<void> toggleTorch() async => toggles++;

  @override
  Future<BarcodeCapture?> analyzeImage(
    String path, {
    List<BarcodeFormat> formats = const <BarcodeFormat>[],
  }) async {
    analyzedPath = path;
    if (failAnalyze) throw StateError('analyze failed');
    return analyzed;
  }

  @override
  Widget buildCameraView() => const SizedBox.expand(key: ValueKey('view'));
}

class _FakeAndroidPicker extends ImagePickerAndroid
    with MockPlatformInterfaceMixin {
  XFile? picked;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async => picked;
}

class _FakePicker extends ImagePickerPlatform with MockPlatformInterfaceMixin {
  XFile? picked;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async => picked;
}

const _qr = Barcode(rawValue: 'upi://pay?pa=a@b');

void main() {
  late _FakeScanner scanner;
  late _FakePicker picker;
  late MobileScannerCamera camera;

  setUp(() {
    scanner = _FakeScanner();
    picker = _FakePicker();
    MobileScannerPlatform.instance = scanner;
    ImagePickerPlatform.instance = picker;
    camera = MobileScannerCamera();
  });

  tearDown(() => camera.dispose());

  test(
    'the gallery: cancelled, a picture without codes, and with one',
    () async {
      expect(await camera.pickFromGallery(), isNull);
      picker.picked = XFile('/pictures/qr.png');
      expect(await camera.pickFromGallery(), isEmpty);
      scanner.analyzed = const BarcodeCapture(barcodes: [_qr, Barcode()]);
      expect(await camera.pickFromGallery(), ['upi://pay?pa=a@b']);
      expect(scanner.analyzedPath, '/pictures/qr.png');
    },
  );

  test('the gallery uses the Android photo picker', () async {
    final android = _FakeAndroidPicker();
    ImagePickerPlatform.instance = android;
    expect(android.useAndroidPhotoPicker, isFalse);
    await camera.pickFromGallery();
    expect(android.useAndroidPhotoPicker, isTrue);
  });

  test(
    'the cached copy and its folder are deleted, on success and failure',
    () async {
      final root = Directory.systemTemp.createTempSync('pick');
      addTearDown(() => root.deleteSync(recursive: true));
      File copy(String dir) {
        final folder = Directory('${root.path}/$dir')..createSync();
        return File('${folder.path}/qr.png')..writeAsBytesSync([1]);
      }

      final ok = copy('a');
      picker.picked = XFile(ok.path);
      await camera.pickFromGallery();
      expect(ok.existsSync(), isFalse);
      expect(ok.parent.existsSync(), isFalse);

      final shared = copy('b');
      File('${shared.parent.path}/other').writeAsBytesSync([2]);
      picker.picked = XFile(shared.path);
      await camera.pickFromGallery();
      expect(shared.existsSync(), isFalse);
      expect(shared.parent.existsSync(), isTrue);

      scanner.failAnalyze = true;
      final bad = copy('c');
      picker.picked = XFile(bad.path);
      await expectLater(camera.pickFromGallery(), throwsStateError);
      expect(bad.existsSync(), isFalse);
    },
  );

  test('a copy that cannot be deleted never hides the result', () async {
    // Root ignores directory permissions, so the delete would succeed.
    if (Process.runSync('id', ['-u']).stdout.toString().trim() == '0') return;
    final root = Directory.systemTemp.createTempSync('stuck');
    addTearDown(() {
      Process.runSync('chmod', ['-R', '755', root.path]);
      root.deleteSync(recursive: true);
    });
    final folder = Directory('${root.path}/a')..createSync();
    final copy = File('${folder.path}/qr.png')..writeAsBytesSync([1]);
    Process.runSync('chmod', ['555', folder.path]);
    scanner.analyzed = const BarcodeCapture(barcodes: [_qr]);
    picker.picked = XFile(copy.path);
    expect(await camera.pickFromGallery(), ['upi://pay?pa=a@b']);
    expect(copy.existsSync(), isTrue);
  });

  test('on iOS the copy goes but its folder stays', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final root = Directory.systemTemp.createTempSync('ios');
    addTearDown(() => root.deleteSync(recursive: true));
    final copy = File('${root.path}/qr.png')..writeAsBytesSync([1]);
    picker.picked = XFile(copy.path);
    await camera.pickFromGallery();
    expect(copy.existsSync(), isFalse);
    expect(root.existsSync(), isTrue);
  });

  test('the scanner is tuned for speed', () {
    final c = camera.controller;
    expect(c.detectionSpeed, DetectionSpeed.unrestricted);
    expect(c.detectionTimeoutMs, 0);
    expect(c.formats, [BarcodeFormat.qrCode]);
    expect(c.autoZoom, isTrue);
    expect(c.cameraResolution, const Size(1280, 720));
    expect(c.returnImage, isFalse);
  });

  test('the factory builds the real camera', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final camera = container.read(scanCameraFactoryProvider)();
    addTearDown(camera.dispose);
    expect(camera, isA<MobileScannerCamera>());
  });

  Widget preview() => camera.preview(
    overlay: (_) => const Text('overlay'),
    loading: (_) => const Text('loading'),
    denied: (_) => const Text('denied'),
    failed: (_) => const Text('failed'),
  );

  testWidgets('codes are the raw text of detected QR codes; torch follows', (
    tester,
  ) async {
    final seen = <String>[];
    final sub = camera.codes.listen(seen.add);
    addTearDown(sub.cancel);
    await pumpFincy(tester, preview());
    await camera.restart();
    scanner.barcodes.add(const BarcodeCapture(barcodes: [_qr, Barcode()]));
    scanner.torch.add(TorchState.on);
    await tester.pump();
    expect(seen, ['upi://pay?pa=a@b']);
    expect(camera.torchOn.value, isTrue);
    await camera.toggleTorch();
    expect(scanner.toggles, 1);
  });

  testWidgets('no scan window: a code anywhere in the picture scans', (
    tester,
  ) async {
    await pumpFincy(tester, preview());
    final scanner = tester.widget<MobileScanner>(find.byType(MobileScanner));
    expect(scanner.scanWindow, isNull);
    // The overlay is the aim, drawn over the running picture.
    expect(find.text('overlay'), findsOneWidget);
  });

  testWidgets('the preview shows the camera view once it runs', (tester) async {
    await pumpFincy(tester, preview(), settle: false);
    expect(find.text('loading'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('view')), findsOneWidget);
  });

  testWidgets('a denied permission and other failures pick their widget', (
    tester,
  ) async {
    scanner.startError = const MobileScannerException(
      errorCode: MobileScannerErrorCode.permissionDenied,
    );
    await pumpFincy(tester, preview());
    expect(find.text('denied'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    camera.dispose();
    camera = MobileScannerCamera();
    scanner.startError = const MobileScannerException(
      errorCode: MobileScannerErrorCode.genericError,
    );
    await pumpFincy(tester, preview());
    expect(find.text('failed'), findsOneWidget);
  });
}
