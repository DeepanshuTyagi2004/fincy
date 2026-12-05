import 'package:fincy/main.dart' as app;
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('placeholder app shows the app name', (tester) async {
    await tester.pumpWidget(const app.FincyApp());
    expect(find.text('Fincy'), findsOneWidget);
  });

  testWidgets('main starts the app', (tester) async {
    app.main();
    await tester.pump();
    expect(find.byType(app.FincyApp), findsOneWidget);
  });
}
