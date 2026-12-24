// Look at your work: `FINCY_SHOTS=/tmp/shots flutter test test/x_test.dart`, then call `await shoot(tester, 'name');` after pumping (size defaults to 390x844).
// Writes <FINCY_SHOTS>/<name>.png with the real Geist and Material icon fonts; does nothing when FINCY_SHOTS is unset. No golden files.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

bool _fontsLoaded = false;

Future<void> shoot(
  WidgetTester tester,
  String name, {
  Size size = const Size(390, 844),
  double pixelRatio = 1,
}) async {
  final folder = Platform.environment['FINCY_SHOTS'];
  if (folder == null || folder.isEmpty) return;
  final oldSize = tester.view.physicalSize;
  final oldRatio = tester.view.devicePixelRatio;
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  await tester.runAsync(() async {
    await _loadFonts();
    // Lets shaders and images finish loading.
    await Future<void>.delayed(const Duration(milliseconds: 100));
  });
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
  await tester.runAsync(() async {
    final image = await layer.toImage(
      Offset.zero & size,
      pixelRatio: pixelRatio,
    );
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    File('$folder/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
  tester.view
    ..physicalSize = oldSize
    ..devicePixelRatio = oldRatio;
  await tester.pump();
}

Future<void> _loadFonts() async {
  if (_fontsLoaded) return;
  _fontsLoaded = true;
  Future<ByteData> file(String path) async =>
      ByteData.sublistView(await File(path).readAsBytes());
  final geist = FontLoader('Geist');
  for (final weight in ['Light', 'Regular', 'Medium', 'SemiBold', 'Bold']) {
    geist.addFont(file('assets/fonts/Geist-$weight.ttf'));
  }
  await geist.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
  final thin = FontLoader('packages/cupertino_icons/CupertinoIcons')
    ..addFont(
      rootBundle.load('packages/cupertino_icons/assets/CupertinoIcons.ttf'),
    );
  await thin.load();
}
