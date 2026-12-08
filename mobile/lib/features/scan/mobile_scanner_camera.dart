import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'scan_camera.dart';

/// [ScanCamera] over the `mobile_scanner` plugin (CameraX and the bundled
/// on-device ML Kit model on Android, Vision on iOS: no network) and the
/// system photo picker, which needs no storage permission. The camera
/// permission is asked by the plugin when the preview first starts.
class MobileScannerCamera implements ScanCamera {
  MobileScannerCamera()
    : _controller = MobileScannerController(
        formats: const [BarcodeFormat.qrCode],
      ) {
    _controller.addListener(_syncTorch);
  }

  final MobileScannerController _controller;
  final ValueNotifier<bool> _torch = ValueNotifier(false);

  void _syncTorch() =>
      _torch.value = _controller.value.torchState == TorchState.on;

  @override
  Stream<String> get codes => _controller.barcodes.expand(
    (capture) => [
      for (final code in capture.barcodes)
        if (code.rawValue != null) code.rawValue!,
    ],
  );

  @override
  ValueListenable<bool> get torchOn => _torch;

  @override
  Future<void> toggleTorch() => _controller.toggleTorch();

  @override
  Future<List<String>?> pickFromGallery() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) return null;
    final capture = await _controller.analyzeImage(
      picked.path,
      formats: const [BarcodeFormat.qrCode],
    );
    return [
      for (final code in capture?.barcodes ?? const <Barcode>[])
        if (code.rawValue != null) code.rawValue!,
    ];
  }

  @override
  Future<void> restart() => _controller.start();

  @override
  Widget preview({
    required WidgetBuilder loading,
    required WidgetBuilder denied,
    required WidgetBuilder failed,
  }) => MobileScanner(
    controller: _controller,
    placeholderBuilder: loading,
    errorBuilder: (context, error) =>
        error.errorCode == MobileScannerErrorCode.permissionDenied
        ? denied(context)
        : failed(context),
  );

  @override
  void dispose() {
    _controller
      ..removeListener(_syncTorch)
      ..dispose();
    _torch.dispose();
  }
}
