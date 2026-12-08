import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'mobile_scanner_camera.dart';

/// The camera and the picture reader behind the scanner screen: the platform
/// boundary. The real one wraps `mobile_scanner`; tests use a fake.
abstract interface class ScanCamera {
  /// The text of every QR code the camera sees. The same code repeats while
  /// it stays in view.
  Stream<String> get codes;

  /// Whether the torch is lit.
  ValueListenable<bool> get torchOn;

  Future<void> toggleTorch();

  /// Lets the user pick a saved picture and reads its QR codes: null when
  /// nothing was picked, empty when the picture has none.
  Future<List<String>?> pickFromGallery();

  /// Starts the camera again after it failed.
  Future<void> restart();

  /// The live preview, with a widget for each state it cannot show the camera.
  /// [overlay] is drawn over the picture only while the camera runs.
  Widget preview({
    required WidgetBuilder overlay,
    required WidgetBuilder loading,
    required WidgetBuilder denied,
    required WidgetBuilder failed,
  });

  void dispose();
}

/// Makes the camera for one scanner screen. The screen owns what it makes and
/// frees it when it closes: an autoDispose provider read once freed the camera
/// while the screen was still open (the preview hung on "Starting").
final scanCameraFactoryProvider = Provider<ScanCamera Function()>(
  (ref) => MobileScannerCamera.new,
);
