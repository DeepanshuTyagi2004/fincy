import 'dart:async';

import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/catch_up.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../support/shell_harness.dart';
import '../support/splits_app.dart';
import '../support/splits_harness.dart';

/// Every screen that pulls to refresh also takes the deep pull (#123, #124):
/// a short pull checks for new messages, a deep one re-reads everything and
/// says so.
class _FakeCatchUp extends CatchUp {
  _FakeCatchUp(super.ref);

  static int pulls = 0;
  static int hards = 0;

  @override
  Future<void> pull() async => pulls++;

  static Completer<HardRefreshResult> gate = Completer();

  @override
  Future<HardRefreshResult> hardRefresh({
    void Function(HardRefreshResult)? onDecided,
  }) async {
    hards++;
    onDecided?.call(HardRefreshResult.started);
    // Never ends in a test: the pill stays up for the check.
    return gate.future;
  }
}

const _note = 'Re-reading all messages';

final _fake = catchUpProvider.overrideWith((ref) => _FakeCatchUp(ref));

/// Holds a finger down on the page and drags [dy] down, then lets go.
Future<void> _pull(WidgetTester tester, double dy) async {
  final g = await tester.startGesture(const Offset(195, 300));
  for (var moved = 0.0; moved < dy; moved += 10) {
    await g.moveBy(const Offset(0, 10));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await g.up();
  // Not pumpAndSettle: the pill's dot pulses for as long as it is up.
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

/// Both pulls on the open screen, ending with the note on screen.
Future<void> _checkPulls(WidgetTester tester) async {
  await _pull(tester, 130);
  expect((_FakeCatchUp.pulls, _FakeCatchUp.hards), (1, 0));
  expect(find.text(_note), findsNothing);
  await _pull(tester, 320);
  expect((_FakeCatchUp.pulls, _FakeCatchUp.hards), (1, 1));
  expect(find.text(_note), findsOneWidget);
}

void main() {
  setUp(() {
    _FakeCatchUp.pulls = 0;
    _FakeCatchUp.hards = 0;
    _FakeCatchUp.gate = Completer();
  });

  Future<void> open(
    WidgetTester tester,
    String route, {
    List<Override> overrides = const [],
  }) async {
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      initialLocation: route,
      reducedMotion: true,
      overrides: [_fake, ...overrides],
    );
  }

  for (final (name, route) in [
    ('Home', '/home'),
    ('Insights', '/insights'),
    ('Transactions', '/transactions'),
    ('Calendar', '/calendar'),
    ('Profile', '/profile'),
  ]) {
    shellTest('$name: short pull pulls, deep pull re-reads and says so', (
      tester,
    ) async {
      await open(tester, route);
      await _checkPulls(tester);
    });
  }

  shellTest('Budgets: short pull pulls, deep pull re-reads and says so', (
    tester,
  ) async {
    await open(
      tester,
      '/budgets',
      overrides: [
        entitlementProvider.overrideWithValue(const Entitlement(premium: true)),
      ],
    );
    await _checkPulls(tester);
  });

  shellTest('Splits: short pull pulls, deep pull re-reads and says so', (
    tester,
  ) async {
    await openSplits(tester, splitsApi(), overrides: [_fake]);
    await _checkPulls(tester);
  });
}
