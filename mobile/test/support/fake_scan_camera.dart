import 'dart:async';

import 'package:fincy/features/scan/scan_camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// What the fake preview shows.
enum FakeView { ready, loading, denied, failed }

/// The camera boundary, faked: [emit] plays a code the camera sees.
class FakeScanCamera implements ScanCamera {
  FakeView view = FakeView.ready;

  /// What the gallery answers; [galleryFails] makes it throw.
  List<String>? gallery;
  bool galleryFails = false;

  final _codes = StreamController<String>.broadcast();
  final _torch = ValueNotifier(false);
  int torchToggles = 0;
  int restarts = 0;
  bool disposed = false;

  void emit(String raw) => _codes.add(raw);

  @override
  Stream<String> get codes => _codes.stream;

  @override
  ValueListenable<bool> get torchOn => _torch;

  @override
  Future<void> toggleTorch() async {
    torchToggles++;
    _torch.value = !_torch.value;
  }

  @override
  Future<List<String>?> pickFromGallery() async {
    if (galleryFails) throw StateError('unreadable');
    return gallery;
  }

  @override
  Future<void> restart() async => restarts++;

  @override
  Widget preview({
    required WidgetBuilder overlay,
    required WidgetBuilder loading,
    required WidgetBuilder denied,
    required WidgetBuilder failed,
  }) => Builder(
    builder: (context) => switch (view) {
      FakeView.ready => Stack(
        fit: StackFit.expand,
        children: [
          const SizedBox.expand(key: ValueKey('preview')),
          overlay(context),
        ],
      ),
      FakeView.loading => loading(context),
      FakeView.denied => denied(context),
      FakeView.failed => failed(context),
    },
  );

  @override
  void dispose() {
    disposed = true;
    _codes.close();
    _torch.dispose();
  }
}
