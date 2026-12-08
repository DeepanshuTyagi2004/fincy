import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'scan_camera.dart';

/// [ScanCamera] over the `mobile_scanner` plugin (CameraX and the bundled
/// on-device ML Kit model on Android, Vision on iOS; pictures are never sent
/// anywhere, though the ML Kit SDK reports diagnostics) and the
/// Android system photo picker (no storage permission; the chosen picture is
/// read on the phone and deleted right after). The camera permission is asked
/// by the plugin when the preview first starts.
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
    // Without this flag image_picker_android opens the document picker.
    final platform = ImagePickerPlatform.instance;
    if (platform is ImagePickerAndroid) platform.useAndroidPhotoPicker = true;
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) return null;
    try {
      final capture = await _controller.analyzeImage(
        picked.path,
        formats: const [BarcodeFormat.qrCode],
      );
      return [
        for (final code in capture?.barcodes ?? const <Barcode>[])
          if (code.rawValue != null) code.rawValue!,
      ];
    } finally {
      _deletePicked(picked.path);
    }
  }

  /// Removes the picker's copy once read. On Android it sits in the app cache
  /// as `{cache}/{uuid}/{file}`, so its empty folder goes too. On iOS the
  /// picker writes straight into the temporary directory, which must stay.
  /// A failed delete never replaces the scan result.
  void _deletePicked(String path) {
    try {
      final file = File(path);
      if (file.existsSync()) file.deleteSync();
      if (defaultTargetPlatform != TargetPlatform.android) return;
      final folder = file.parent;
      if (folder.existsSync() && folder.listSync().isEmpty) folder.deleteSync();
    } on FileSystemException {
      // The copy is in the app's own cache; the system clears it in time.
    }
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
