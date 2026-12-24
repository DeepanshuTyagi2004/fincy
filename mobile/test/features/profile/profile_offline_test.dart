import 'package:fincy/app/api/api_exception.dart';
import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/profile/profile_providers.dart';
import 'package:fincy/widgets/states.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';
import '../../support/fake_api.dart';
import '../../support/profile_harness.dart';
import '../../support/shell_harness.dart';

class _FailingProfile extends ProfileNotifier {
  _FailingProfile(this.error);
  final ApiException error;

  @override
  Future<UserProfile> build() async => throw error;
}

List<LedgerEntry> _ledger() => [
  entry(
    id: 1,
    paise: 100000,
    direction: Direction.credit,
    at: DateTime.utc(2026, 11, 1),
  ),
  for (var i = 0; i < 5; i++)
    entry(id: 2 + i, paise: 10000, at: DateTime.utc(2026, 11, 2 + i)),
];

void main() {
  group('profile with the backend down', () {
    shellTest('on-device stats show; the account block says No internet', (
      tester,
    ) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        size: const Size(390, 3000),
        overrides: [
          ledgerOf(_ledger()),
          profileProvider.overrideWith(
            () => _FailingProfile(const ApiException.offline()),
          ),
          referralProvider.overrideWith(
            (ref) => throw const ApiException.offline(),
          ),
        ],
      );
      expect(find.text('No internet'), findsOneWidget);
      expect(find.byType(ErrorState), findsNothing);
      expect(find.text('1 account'), findsOneWidget);
      expect(find.text('Steady saver'), findsOneWidget);
      expect(find.textContaining('Saved 50%'), findsOneWidget);
      expect(find.textContaining('6 payments'), findsOneWidget);
    });

    shellTest('a server failure says Can\'t reach Fincy', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        size: const Size(390, 3000),
        overrides: [
          ledgerOf(_ledger()),
          profileProvider.overrideWith(
            () => _FailingProfile(const ApiException.unreachable()),
          ),
        ],
      );
      expect(find.text("Can't reach Fincy"), findsOneWidget);
      expect(find.textContaining('Saved 50%'), findsOneWidget);
    });

    shellTest('while messages are being read, no totals show', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        settled: false,
        overrides: [ledgerOf(_ledger())],
      );
      expect(find.text('Aarav Sharma'), findsOneWidget);
      expect(find.byType(ReadingState), findsOneWidget);
      expect(find.textContaining('Saved 50%'), findsNothing);
      expect(find.byKey(const ValueKey('profile-mood')), findsNothing);
    });

    shellTest('a ledger failure shows an error with retry', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        overrides: [
          ledgerProvider.overrideWith((ref) => Stream.error(StateError('x'))),
        ],
      );
      expect(find.byType(ErrorState), findsOneWidget);
    });

    shellTest('Premium that cannot be confirmed is not shown as Free', (
      tester,
    ) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        overrides: [
          ledgerOf(_ledger()),
          entitlementProvider.overrideWithValue(Entitlement.unconfirmedFree),
        ],
      );
      expect(
        find.byKey(const ValueKey('profile-plan-unconfirmed')),
        findsOneWidget,
      );
      expect(find.text('Free'), findsNothing);
    });

    shellTest('Settings says so too', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        location: '/settings',
        overrides: [
          entitlementProvider.overrideWithValue(Entitlement.unconfirmedFree),
        ],
      );
      await see(
        tester,
        find.byKey(const ValueKey('settings-plan-unconfirmed')),
      );
      expect(
        find.byKey(const ValueKey('settings-plan-unconfirmed')),
        findsOneWidget,
      );
      expect(find.text('Free'), findsNothing);
    });

    shellTest('the plan page says so too', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        location: '/settings/plan',
        overrides: [
          entitlementProvider.overrideWithValue(Entitlement.unconfirmedFree),
        ],
      );
      expect(find.byKey(const ValueKey('plan-unconfirmed')), findsOneWidget);
    });

    shellTest('milestones wait while messages are being read', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        location: '/milestones',
        settled: false,
        overrides: [ledgerOf(_ledger())],
      );
      expect(find.byType(ReadingState), findsOneWidget);
    });

    shellTest('milestones: invite is left out when referral is unknown', (
      tester,
    ) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        location: '/milestones',
        overrides: [
          ledgerOf(_ledger()),
          referralProvider.overrideWith(
            (ref) => throw const ApiException.offline(),
          ),
        ],
      );
      expect(find.text('Invite a friend'), findsNothing);
      expect(find.text('30 days tracked'), findsOneWidget);
    });
  });
}
