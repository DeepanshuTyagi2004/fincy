import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/clock.dart';
import 'package:fincy/app/gmail/gmail_sync.dart';
import 'package:fincy/app/import_controller.dart';
import 'package:fincy/app/live_inbox.dart';
import 'package:fincy/app/notification_ingest.dart';
import 'package:fincy/app/providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_host_api.dart';
import '../support/memory_key_store.dart';
import '../support/shell_harness.dart';

class _Import extends ImportController {
  int starts = 0;

  @override
  Future<void> start() async => starts++;
}

class _Access extends NotificationAccess {
  int syncs = 0;

  @override
  Future<void> sync() async => syncs++;
}

class _Gmail extends GmailSync {
  _Gmail(super.ref);

  int calls = 0;

  @override
  Future<void> poll() async => calls++;
}

Future<void> _signal(WidgetTester tester, String method) async {
  const codec = StandardMessageCodec();
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'dev.flutter.pigeon.fincy.FincyEventsApi.$method',
    codec.encodeMessage(<Object?>[]),
    (_) {},
  );
}

Future<void> _real(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 150)),
  );
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  test('inboxChanged reads SMS, notificationQueued reads the queue', () async {
    final import = _Import();
    final access = _Access();
    final c = ProviderContainer(
      overrides: [
        initialAuthStateProvider.overrideWithValue(const Ready()),
        importControllerProvider.overrideWith(() => import),
        notificationAccessProvider.overrideWith(() => access),
        gmailSyncProvider.overrideWith(_Gmail.new),
        keyStoreProvider.overrideWithValue(MemoryKeyStore()),
        clockSourceProvider.overrideWithValue(DateTime.now),
      ],
    );
    addTearDown(c.dispose);
    final live = c.read(liveInboxProvider);
    live.inboxChanged();
    await Future<void>.delayed(Duration.zero);
    expect([import.starts, access.syncs], [1, 0]);
    live.notificationQueued();
    await Future<void>.delayed(Duration.zero);
    expect([import.starts, access.syncs], [1, 1]);
    expect((c.read(gmailSyncProvider) as _Gmail).calls, 0);
  });

  test('readInBackground and ledgerChanged trigger no read yet', () async {
    final import = _Import();
    final access = _Access();
    final c = ProviderContainer(
      overrides: [
        initialAuthStateProvider.overrideWithValue(const Ready()),
        importControllerProvider.overrideWith(() => import),
        notificationAccessProvider.overrideWith(() => access),
        gmailSyncProvider.overrideWith(_Gmail.new),
        keyStoreProvider.overrideWithValue(MemoryKeyStore()),
        clockSourceProvider.overrideWithValue(DateTime.now),
      ],
    );
    addTearDown(c.dispose);
    final live = c.read(liveInboxProvider);
    live.readInBackground();
    live.ledgerChanged();
    await Future<void>.delayed(Duration.zero);
    expect([import.starts, access.syncs], [0, 0]);
    expect((c.read(gmailSyncProvider) as _Gmail).calls, 0);
  });

  group('ImportLifecycle', () {
    shellTest('Android: a native signal reads the inbox; unmounting '
        'unregisters', (tester) async {
      final engine = await openEngine(tester);
      final host = FakeHostApi(inbox: sampleInbox());
      await pumpApp(
        tester,
        engine,
        host: host,
        platform: TargetPlatform.android,
        importOnOpen: true,
        settle: false,
      );
      await _real(tester);
      final before = host.pageCalls;
      host.inbox.add(
        inboxRow(99, 'hdfc_upi_credit', DateTime.utc(2026, 12, 9, 7)),
      );
      await _signal(tester, 'inboxChanged');
      await _real(tester);
      expect(host.pageCalls, greaterThan(before));

      await tester.pumpWidget(const SizedBox());
      final after = host.pageCalls;
      await _signal(tester, 'inboxChanged');
      await _real(tester);
      expect(host.pageCalls, after);
    });

    shellTest('iPhone sets nothing up', (tester) async {
      final engine = await openEngine(tester);
      final host = FakeHostApi(inbox: sampleInbox());
      await pumpApp(
        tester,
        engine,
        host: host,
        platform: TargetPlatform.iOS,
        settle: false,
      );
      await _signal(tester, 'inboxChanged');
      await _real(tester);
      expect(host.pageCalls, 0);
    });
  });
}
