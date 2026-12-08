import 'package:fincy/app/import_controller.dart' show platformProvider;
import 'package:fincy/features/scan/gesture_guide_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

Future<void> _open(WidgetTester tester, TargetPlatform platform) => pumpFincy(
  tester,
  ProviderScope(
    overrides: [platformProvider.overrideWithValue(platform)],
    child: const GestureGuidePage(),
  ),
  size: const Size(390, 2400),
);

void main() {
  testWidgets(
    'Android: the widget, tile and shortcut steps, no Fincy Scan app',
    (tester) async {
      await _open(tester, TargetPlatform.android);
      expect(find.text('Add the Fincy scan widget'), findsOneWidget);
      expect(find.textContaining('tap Widgets'), findsOneWidget);
      expect(find.text('Quick Settings tile'), findsOneWidget);
      expect(find.text('Long-press the Fincy icon'), findsOneWidget);
      expect(
        find.textContaining('Fincy › tap the gear › Scan to pay'),
        findsOne,
      );
      expect(find.textContaining('One UI 6 or older'), findsOneWidget);
      expect(find.textContaining('App shortcut › Scan to pay'), findsOneWidget);
      expect(
        find.textContaining('tile or the Fincy home-screen widget'),
        findsOne,
      );
      expect(find.textContaining('Fincy Scan'), findsNothing);
    },
  );

  testWidgets('iPhone keeps its own steps only', (tester) async {
    await _open(tester, TargetPlatform.iOS);
    expect(find.textContaining('Back Tap'), findsOneWidget);
    expect(find.text('Add the Fincy scan widget'), findsNothing);
  });
}
