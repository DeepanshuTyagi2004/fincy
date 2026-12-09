import 'package:fincy/app/theme/home_tokens.dart';
import 'package:fincy/features/shell/fincy_snack.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<SnackBar> _show(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                showFincySnack(ScaffoldMessenger.of(context), 'Saved'),
            child: const Text('go'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('go'));
  await tester.pump();
  return tester.widget<SnackBar>(find.byType(SnackBar));
}

void main() {
  testWidgets('a tall screen lifts the note above the nav bar', (tester) async {
    final snack = await _show(tester, const Size(390, 844));
    expect((snack.margin! as EdgeInsets).bottom, ShellTokens.snackLift);
  });

  testWidgets('a short screen lifts it less so it stays on screen', (
    tester,
  ) async {
    const height = 400.0;
    final snack = await _show(tester, const Size(320, height));
    expect((snack.margin! as EdgeInsets).bottom, height * snackMaxLiftShare);
  });
}
