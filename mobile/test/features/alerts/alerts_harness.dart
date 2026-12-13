import 'package:fincy/app/clock.dart';
import 'package:fincy/app/import_controller.dart' show hostApiProvider;
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/onboarding/notification_permission.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_host_api.dart';
import '../../support/flow_harness.dart';
import '../../support/memory_key_store.dart';
import '../../support/shell_harness.dart';

/// 2026-12-10 11:30 IST.
final alertsNow = DateTime.utc(2026, 12, 10, 6);

/// Today's debits at [hours] UTC on 2026-12-10, to shops the merchant
/// directory does not know, so none is sorted.
List<IncomingSms> todaySms(List<int> hours) => [
  for (final (i, h) in hours.indexed)
    fixtureSms(
      const ['hdfc_upi_sent', 'sbi_upi_debit', 'icici_upi_debit'][i],
      receivedAt: DateTime.utc(2026, 12, 10, h),
      rename: const {
        'SWIGGY': 'RAJU KIRANA',
        'CHAI POINT': 'MOHAN STALL',
        'AMAZON PAY': 'LOCAL SHOP',
      },
    ),
];

class AlertsRig {
  AlertsRig(this.engine, this.host) {
    container = ProviderContainer(
      overrides: [
        engineProvider.overrideWithValue(engine),
        keyStoreProvider.overrideWithValue(keys),
        hostApiProvider.overrideWithValue(host),
        notificationPermissionProvider.overrideWithValue(notifications),
        clockSourceProvider.overrideWithValue(() => alertsNow),
      ],
    );
    addTearDown(container.dispose);
  }

  final FincyEngine engine;
  final keys = MemoryKeyStore();
  final FakeHostApi host;
  final notifications = FakeNotifications();
  late final ProviderContainer container;
}

Future<AlertsRig> openRig(
  List<IncomingSms> messages, {
  FakeHostApi? host,
}) async {
  final engine = await openMemoryEngine();
  addTearDown(engine.close);
  // Balance gaps count from the first read: start it before the (past) test
  // messages arrive.
  await engine.balanceGaps(now: DateTime.utc(2026, 12, 1));
  await engine.ingest(messages);
  return AlertsRig(engine, host ?? FakeHostApi());
}
