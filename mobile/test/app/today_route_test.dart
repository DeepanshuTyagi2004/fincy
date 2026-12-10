import 'package:fincy/app/routes.dart';
import 'package:fincy/features/today/today_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/alerts/alerts_harness.dart' show alertsNow, todaySms;
import '../support/shell_harness.dart';

void main() {
  shellTest('the real router serves /today with the Today page', (
    tester,
  ) async {
    final engine = await openEngine(tester, messages: todaySms([5, 6]));
    await pumpApp(
      tester,
      engine,
      initialLocation: Routes.today,
      clock: () => alertsNow,
      reducedMotion: true,
    );
    expect(find.byType(TodayPage), findsOneWidget);
  });
}
