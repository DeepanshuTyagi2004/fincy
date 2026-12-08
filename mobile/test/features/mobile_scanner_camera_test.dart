import 'dart:async';

import 'package:fincy/features/scan/mobile_scanner_camera.dart';
import 'package:fincy/features/scan/scan_camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
    return analyzed;
  }

  @override
  Widget buildCameraView() => const SizedBox.expand(key: ValueKey('view'));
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

  test('the provider builds the real camera and frees it with the screen', () {
    final container = ProviderContainer();
    final sub = container.listen(scanCameraProvider, (_, _) {});
    expect(sub.read(), isA<MobileScannerCamera>());
    container.dispose();
  });

  Widget preview() => camera.preview(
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
