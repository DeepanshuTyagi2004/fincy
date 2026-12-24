import 'dart:async';
import 'dart:io' show SocketException;

import 'package:fincy/app/api/api_providers.dart';
import 'package:fincy/app/api/session_store.dart' show DeviceId;
import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/import_controller.dart' show platformProvider;
import 'package:fincy/app/push.dart';
import 'package:fincy/app/theme/fincy_theme.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:fincy/app/providers.dart'
    show ambientMotionProvider, engineProvider, keyStoreProvider;
import 'package:fincy/features/profile/profile_providers.dart';
import 'package:fincy/features/onboarding/notification_permission.dart';
import 'package:fincy/features/splits/people_repository.dart';
import 'package:fincy/widgets/fincy_toggle.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter/material.dart'
    show
        AppLifecycleState,
        BuildContext,
        Builder,
        MaterialApp,
        Scaffold,
        SizedBox,
        SnackBar,
        Text;
import 'package:fincy_engine/fincy_engine.dart' show FincyEngine, Paise;
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';
import '../support/profile_harness.dart';
import '../support/shell_harness.dart';
import '../support/splits_app.dart';
import '../support/splits_harness.dart';

class _FakeMessaging implements PushMessaging {
  String? current = 'tok-1';
  final refresh = StreamController<String>.broadcast();
  final messages = StreamController<PushMessage>.broadcast();
  final opened = StreamController<PushMessage>.broadcast();
  PushMessage? initial;
  int deleted = 0;
  bool tokenThrows = false;
  bool allow = true;
  bool permissionThrows = false;
  int asked = 0;

  @override
  Future<bool> requestPermission() async {
    asked++;
    if (permissionThrows) throw StateError('no prompt');
    return allow;
  }

  @override
  Future<String?> token() async {
    if (tokenThrows) throw StateError('no APNs token');
    return current;
  }

  @override
  Stream<String> get onTokenRefresh => refresh.stream;

  @override
  Stream<PushMessage> get onMessage => messages.stream;

  @override
  Stream<PushMessage> get onOpened => opened.stream;

  @override
  Future<PushMessage?> initialMessage() async => initial;

  @override
  Future<void> deleteToken() async => deleted++;
}

class _FakePermission implements NotificationPermission {
  _FakePermission({this.granted = false});

  bool granted;
  int requests = 0;

  @override
  Future<bool> request() async {
    requests++;
    return granted;
  }

  @override
  Future<bool> isGranted() async => granted;
}

class _FakeUi implements PushUi {
  final bodies = <String>[];
  final opens = <(String, String?)>[];

  @override
  void showBody(String body) => bodies.add(body);

  @override
  void open(String route, {String? splitId}) => opens.add((route, splitId));
}

class _Rig {
  _Rig({
    TargetPlatform platform = TargetPlatform.android,
    NotificationPermission? permission,
  }) {
    api = FakeApi()
      ..on('PUT', '/v1/me/push-token', (_) => const FakeReply(204))
      ..on('DELETE', '/v1/me/push-token', (_) => const FakeReply(204))
      ..on('POST', '/v1/auth/logout', (_) => const FakeReply(204))
      ..on(
        'GET',
        '/v1/invites',
        (_) => const FakeReply(200, {
          'incoming': <Object>[],
          'outgoing': <Object>[],
        }),
      );
    harness = ApiHarness(api, session: oldSession);
    container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(harness.client),
        deviceIdProvider.overrideWithValue(DeviceId(harness.keys)),
        keyStoreProvider.overrideWithValue(harness.keys),
        pushMessagingProvider.overrideWithValue(messaging),
        platformProvider.overrideWithValue(platform),
        initialAuthStateProvider.overrideWithValue(const Ready()),
        if (permission != null)
          notificationPermissionProvider.overrideWithValue(permission),
      ],
    );
    service = container.read(pushServiceProvider)..ui = ui;
  }

  late final FakeApi api;
  late final ApiHarness harness;
  late final ProviderContainer container;
  late final PushService service;
  final messaging = _FakeMessaging();
  final ui = _FakeUi();

  List<SeenRequest> puts() =>
      api.requests.where((r) => r.method == 'PUT').toList();
}

Future<bool> _yes() async => true;

Future<void> _drain() => Future<void>.delayed(const Duration(milliseconds: 20));

class _SpyService extends PushService {
  _SpyService(super.ref);

  int asked = 0;

  @override
  Future<void> askOnce(Future<bool?> Function() wantsIt) async => asked++;
}

class _AskingService extends PushService {
  _AskingService(super.ref);

  bool? answer;

  @override
  Future<void> askOnce(Future<bool?> Function() wantsIt) async =>
      answer = await wantsIt();
}

/// Awaits an engine write with frames pumped: a write re-reads the ledger
/// through streams that only the frame loop drives.
Future<void> _write(WidgetTester tester, Future<void> change) async {
  var done = false;
  final pending = change.whenComplete(() => done = true);
  while (!done) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  await pending;
}

void main() {
  test('fromRaw keeps the body and turns data values to text', () {
    final m = PushMessage.fromRaw('Asha invited you', {
      'kind': 'invite',
      'n': 3,
      'gone': null,
    });
    expect(m.body, 'Asha invited you');
    expect(m.data, {'kind': 'invite', 'n': '3'});
    expect(PushMessage.fromRaw(null, {}).body, isNull);
  });

  test('no push: every call does nothing', () async {
    // Built at run time (not const) so the constructor itself runs.
    // ignore: prefer_const_constructors
    final m = UnavailablePushMessaging();
    expect(await m.requestPermission(), isFalse);
    expect(await m.token(), isNull);
    expect(await m.initialMessage(), isNull);
    await m.deleteToken();
    expect(await m.onTokenRefresh.isEmpty, isTrue);
    expect(await m.onMessage.isEmpty, isTrue);
    expect(await m.onOpened.isEmpty, isTrue);
  });

  testWidgets('the Splits tab wrapper asks for permission once it shows', (
    tester,
  ) async {
    late _SpyService spy;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pushServiceProvider.overrideWith((ref) => spy = _SpyService(ref)),
        ],
        // Not const: a const widget never runs its constructor, and the
        // coverage gate then reads that line as missed.
        // ignore: prefer_const_constructors
        child: MaterialApp(
          // ignore: prefer_const_constructors
          home: PushPermissionAsk(child: const Text('splits tab')),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('splits tab'), findsOneWidget);
    expect(spy.asked, 1);
  });

  testWidgets('the question comes first: only "Turn on" goes further', (
    tester,
  ) async {
    late _AskingService service;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ambientMotionProvider.overrideWithValue(false),
          pushServiceProvider.overrideWith(
            (ref) => service = _AskingService(ref),
          ),
        ],
        child: MaterialApp(
          theme: FincyTheme.dark(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: PushPermissionAsk(child: const Text('splits tab')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hear about splits?'), findsOneWidget);
    await tester.tap(find.text('Turn on'));
    await tester.pumpAndSettle();
    expect(service.answer, isTrue);
  });

  test('token registered after sign-in and on refresh', () async {
    final rig = _Rig();
    await rig.service.start();
    await _drain();
    final first = rig.puts().single;
    expect(first.path, '/v1/me/push-token');
    final body = first.body! as Map<String, Object?>;
    expect(body['token'], 'tok-1');
    expect(body['platform'], 'android');
    expect(body['deviceId'], isNotEmpty);

    rig.messaging.refresh.add('tok-2');
    await _drain();
    expect(rig.puts(), hasLength(2));
    expect((rig.puts().last.body! as Map<String, Object?>)['token'], 'tok-2');
    // A second start is a no-op: still one listener, no extra register.
    await rig.service.start();
    await _drain();
    expect(rig.puts(), hasLength(2));
  });

  test('unregistered on sign-out', () async {
    final rig = _Rig();
    await rig.service.start();
    await rig.container.read(accountActionsProvider).leave();
    final deletes = rig.api.requests.where((r) => r.method == 'DELETE');
    expect(deletes, hasLength(1));
    expect(
      (deletes.single.body! as Map<String, Object?>)['deviceId'],
      (rig.puts().single.body! as Map<String, Object?>)['deviceId'],
    );
    expect(rig.messaging.deleted, 1);
    // The token call went out before the session was dropped.
    expect(deletes.single.authorization, isNotNull);
    // Nothing registers after sign-out.
    rig.messaging.refresh.add('late');
    await _drain();
    expect(rig.puts(), hasLength(1));
  });

  test('a failed unregister never blocks sign-out', () async {
    final rig = _Rig();
    rig.api.on('DELETE', '/v1/me/push-token', (_) => const FakeReply(500));
    await rig.service.start();
    await rig.service.unregister();
    expect(rig.messaging.deleted, 1);
  });

  test(
    'a forced sign-out resets, and the next account registers again',
    () async {
      final rig = _Rig();
      await rig.service.start();
      expect(rig.puts(), hasLength(1));
      // No session call: only the local token goes.
      await rig.service.reset();
      expect(rig.messaging.deleted, 1);
      expect(rig.api.requests.where((r) => r.method == 'DELETE'), isEmpty);
      rig.messaging.refresh.add('ignored');
      await _drain();
      expect(rig.puts(), hasLength(1));
      rig.messaging.current = 'tok-new';
      await rig.service.start();
      await _drain();
      expect(rig.puts(), hasLength(2));
      expect(
        (rig.puts().last.body! as Map<String, Object?>)['token'],
        'tok-new',
      );
    },
  );

  test('a cold-start tap survives a token call that throws', () async {
    final rig = _Rig();
    rig.messaging
      ..tokenThrows = true
      ..initial = const PushMessage(data: {'kind': 'invite'});
    await rig.service.start();
    expect(rig.ui.opens, [('/splits', null)]);
  });

  group('openDetailWhenReady', () {
    testWidgets('opens with the context once it is there', (tester) async {
      BuildContext? ctx;
      final opened = <String>[];
      openDetailWhenReady(
        context: () => ctx,
        mounted: () => true,
        splitId: 's1',
        open: (_, id) => opened.add(id),
      );
      await tester.pumpWidget(
        Builder(
          builder: (c) {
            ctx = null;
            return const SizedBox();
          },
        ),
      );
      expect(opened, isEmpty);
      // Present from the second frame on.
      await tester.pumpWidget(
        Builder(
          builder: (c) {
            ctx = c;
            return const SizedBox();
          },
        ),
      );
      await tester.pump();
      expect(opened, ['s1']);
    });

    testWidgets('no context twice: gives up without opening', (tester) async {
      final opened = <String>[];
      openDetailWhenReady(
        context: () => null,
        mounted: () => true,
        splitId: 's1',
        open: (_, id) => opened.add(id),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(opened, isEmpty);
    });

    testWidgets('does nothing once unmounted', (tester) async {
      final opened = <String>[];
      await tester.pumpWidget(
        Builder(
          builder: (c) {
            openDetailWhenReady(
              context: () => c,
              mounted: () => false,
              splitId: 's1',
              open: (_, id) => opened.add(id),
            );
            return const SizedBox();
          },
        ),
      );
      await tester.pump();
      expect(opened, isEmpty);
    });
  });

  group('askOnce', () {
    Future<List<int>?> flag(_Rig rig) =>
        rig.harness.keys.read('push_permission_asked');

    test(
      'iOS asks the first time, remembers, and registers the token',
      () async {
        final rig = _Rig(platform: TargetPlatform.iOS);
        await rig.service.start();
        rig.api.requests.clear();
        await rig.service.askOnce(_yes);
        expect(rig.messaging.asked, 1);
        expect(await flag(rig), isNotNull);
        expect(
          (rig.puts().single.body! as Map<String, Object?>)['platform'],
          'ios',
        );
        await rig.service.askOnce(_yes);
        expect(rig.messaging.asked, 1);
      },
    );

    test('a later run does not ask again', () async {
      final rig = _Rig(platform: TargetPlatform.iOS);
      await rig.harness.keys.write('push_permission_asked', [49]);
      await rig.service.askOnce(_yes);
      expect(rig.messaging.asked, 0);
    });

    test('a refusal is remembered and registers nothing', () async {
      final rig = _Rig(platform: TargetPlatform.iOS);
      rig.messaging.allow = false;
      await rig.service.start();
      rig.api.requests.clear();
      await rig.service.askOnce(_yes);
      expect(await flag(rig), isNotNull);
      expect(rig.puts(), isEmpty);
    });

    test('a prompt that fails is not remembered', () async {
      final rig = _Rig(platform: TargetPlatform.iOS);
      rig.messaging.permissionThrows = true;
      await rig.service.askOnce(_yes);
      expect(await flag(rig), isNull);
    });

    test('Android asks for the system permission once when it is not '
        'granted', () async {
      final permission = _FakePermission();
      final rig = _Rig(permission: permission);
      await rig.service.askOnce(_yes);
      expect(permission.requests, 1);
      expect(await flag(rig), isNotNull);
      // The iOS prompt is not used.
      expect(rig.messaging.asked, 0);
      // A later run (a new service on the same store) does not ask again.
      final later = _Rig(permission: permission);
      await later.harness.keys.write('push_permission_asked', [49]);
      await later.service.askOnce(_yes);
      expect(permission.requests, 1);
    });

    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      test('$platform: "Not now" shows no system prompt, for good', () async {
        final permission = _FakePermission();
        final rig = _Rig(platform: platform, permission: permission);
        await rig.service.askOnce(() async => false);
        expect(permission.requests, 0);
        expect(rig.messaging.asked, 0);
        expect(await flag(rig), isNotNull);
        // The switch in Settings still gets to the system prompt.
        await rig.service.allow();
        expect(permission.requests + rig.messaging.asked, 1);
      });

      test('$platform: a question that was not put is asked later', () async {
        final permission = _FakePermission();
        final rig = _Rig(platform: platform, permission: permission);
        await rig.service.askOnce(() async => null);
        expect(permission.requests + rig.messaging.asked, 0);
        expect(await flag(rig), isNull);
      });
    }

    test(
      'Android does not ask when notifications are already allowed',
      () async {
        final permission = _FakePermission(granted: true);
        final rig = _Rig(permission: permission);
        await rig.service.askOnce(_yes);
        expect(permission.requests, 0);
        expect(await flag(rig), isNull);
      },
    );
  });

  group('token races', () {
    test('a register that resolves after sign-out is taken back', () async {
      final rig = _Rig();
      final held = Completer<void>();
      rig.api.on('PUT', '/v1/me/push-token', (_) {
        rig.api.gate = held.future;
        return const FakeReply(204);
      });
      rig.api.on('DELETE', '/v1/me/push-token', (_) {
        rig.api.gate = null;
        return const FakeReply(204);
      });
      unawaited(rig.service.start());
      await _drain();
      await rig.service.unregister();
      held.complete();
      await _drain();
      final deletes = rig.api.requests.where((r) => r.method == 'DELETE');
      // The sign-out's own, then the one for the register that came after it.
      expect(deletes, hasLength(2));
    });

    test(
      'a sign-out does not delete the token a newer start registered',
      () async {
        final rig = _Rig();
        final held = Completer<void>();
        rig.api.on('DELETE', '/v1/me/push-token', (_) {
          rig.api.gate = held.future;
          return const FakeReply(204);
        });
        await rig.service.start();
        unawaited(rig.service.unregister());
        await _drain();
        // The next account signs in while the sign-out call is still out.
        unawaited(rig.service.start());
        held.complete();
        await _drain();
        expect(rig.messaging.deleted, 0);
        expect(rig.puts(), hasLength(2));
      },
    );
  });

  test('routeFor maps each kind', () {
    String? route(String kind, {String? group}) =>
        PushService.routeFor({'kind': kind, 'groupId': ?group});
    expect(route('invite'), '/splits');
    expect(route('invite_accepted'), '/splits');
    expect(route('settlement'), '/splits');
    expect(route('split_added', group: 'g1'), '/group/g1');
    expect(route('split_edited', group: 'g1'), '/group/g1');
    expect(route('split_deleted', group: 'g1'), '/group/g1');
    expect(route('split_added'), '/splits');
    expect(route('mystery'), isNull);
    expect(PushService.routeFor(const {}), isNull);
  });

  test('a tap opens the route, and the split for a split kind', () async {
    final rig = _Rig();
    await rig.service.start();
    rig.messaging.opened.add(
      const PushMessage(
        data: {'kind': 'split_added', 'groupId': 'g1', 'splitId': 's9'},
      ),
    );
    rig.messaging.opened.add(
      const PushMessage(data: {'kind': 'invite', 'inviteId': 'i1'}),
    );
    rig.messaging.opened.add(const PushMessage(data: {'kind': 'unknown'}));
    await _drain();
    expect(rig.ui.opens, [('/group/g1', 's9'), ('/splits', null)]);
  });

  test('the tap that started the app is followed', () async {
    final rig = _Rig();
    rig.messaging.initial = const PushMessage(
      data: {'kind': 'settlement', 'groupId': 'g1'},
    );
    await rig.service.start();
    expect(rig.ui.opens, [('/splits', null)]);
  });

  test('foreground message refreshes invites and shows the body', () async {
    final rig = _Rig();
    await rig.service.start();
    final sub = rig.container.listen(invitesProvider, (_, _) {});
    await rig.container.read(invitesProvider.future);
    expect(rig.api.count('GET', '/v1/invites'), 1);
    rig.messaging.messages.add(
      const PushMessage(body: 'Asha invited you', data: {'kind': 'invite'}),
    );
    await _drain();
    await rig.container.read(invitesProvider.future);
    expect(rig.api.count('GET', '/v1/invites'), 2);
    expect(rig.ui.bodies, ['Asha invited you']);
    sub.close();
  });

  shellTest(
    'split updates switch is off and disabled until the profile loads',
    (tester) async {
      final engine = await openEngine(tester);
      final api = FakeApi();
      final rig = ProfileRig(api);
      api.on('GET', '/v1/me', (_) => const FakeReply(500));
      await rig.pump(tester, engine, location: '/settings/notifications');
      await see(tester, find.text('Split updates'));
      final sw = tester.widget<FincyToggle>(find.byType(FincyToggle).last);
      expect(sw.value, isFalse);
      expect(sw.onChanged, isNull);
    },
  );

  shellTest('split updates switch calls setSplitPush', (tester) async {
    final engine = await openEngine(tester);
    late final ProfileRig rig;
    final api = FakeApi()
      ..on('PATCH', '/v1/me', (r) {
        final on = (r.body! as Map<String, Object?>)['splitPush'];
        rig.user = userJson()..['splitPush'] = on;
        return FakeReply(200, rig.user);
      });
    rig = ProfileRig(api)..user = (userJson()..['splitPush'] = true);
    await rig.pump(tester, engine, location: '/settings/notifications');
    await see(tester, find.text('Split updates'));
    expect(
      tester.widget<FincyToggle>(find.byType(FincyToggle).last).value,
      isTrue,
    );
    await tester.tap(find.text('Split updates'));
    await settleReal(tester);
    final patch = api.requests.singleWhere((r) => r.method == 'PATCH');
    expect(patch.path, '/v1/me');
    expect(patch.body, {'splitPush': false});
    expect(
      tester.widget<FincyToggle>(find.byType(FincyToggle).last).value,
      isFalse,
    );
    await tester.tap(find.text('Split updates'));
    await settleReal(tester);
    expect(
      tester.widget<FincyToggle>(find.byType(FincyToggle).last).value,
      isTrue,
    );
  });

  shellTest('split updates switch goes back when the save fails', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    final api = FakeApi()..on('PATCH', '/v1/me', (_) => const FakeReply(500));
    final rig = ProfileRig(api)..user = (userJson()..['splitPush'] = true);
    await rig.pump(tester, engine, location: '/settings/notifications');
    await see(tester, find.text('Split updates'));
    await tester.tap(find.text('Split updates'));
    await settleReal(tester);
    expect(api.requests.where((r) => r.method == 'PATCH'), isNotEmpty);
    expect(
      tester.widget<FincyToggle>(find.byType(FincyToggle).last).value,
      isTrue,
    );
    expect(find.byType(SnackBar), findsOneWidget);
  });

  group('a split push brings the payment behind it up to date', () {
    const split = '/v1/splits/e1';

    /// A fully signed-in app with a payment linked to split e1.
    Future<(FincyEngine, _FakeMessaging, FakeApi, int)> open(
      WidgetTester tester,
      Map<String, Object?> body,
    ) async {
      final messaging = _FakeMessaging();
      final api = splitsApi()..on('GET', split, (_) => FakeReply(200, body));
      await openSplits(
        tester,
        api,
        overrides: [pushMessagingProvider.overrideWithValue(messaging)],
        messages: [
          fixtureSms('icici_upi_debit', receivedAt: DateTime.utc(2026, 12, 8)),
        ],
      );
      final context = tester.element(find.byType(Scaffold).first);
      final container = ProviderScope.containerOf(context);
      final engine = container.read(engineProvider);
      final entry = (await tester.runAsync(
        () => engine.watchLedger().first,
      ))!.single;
      await _write(
        tester,
        engine.setSplitShare(entry.id, splitId: 'e1', myShare: Paise(1)),
      );
      await tester.runAsync(container.read(pushServiceProvider).start);
      return (engine, messaging, api, entry.id);
    }

    Future<void> settle(WidgetTester tester) async {
      // Not pumpAndSettle: the reloading lists may animate for a while.
      for (var i = 0; i < 12; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> resume(WidgetTester tester) async {
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);
    }

    Future<Paise?> myShare(WidgetTester tester, FincyEngine engine) async =>
        (await tester.runAsync(
          () => engine.watchLedger().first,
        ))!.single.myShare;

    Map<String, Object?> body({bool deleted = false}) => {
      ...expense(paise: 100),
      'occurredOn': '2026-12-05',
      'updatedBy': null,
      'deleted': deleted,
      'deletedBy': null,
      'fileIds': <Object?>[],
      'shares': [
        {'userId': meId, 'paise': 40},
        {'userId': rohanId, 'paise': 60},
      ],
    };

    shellTest('a message about a deleted split clears my share', (
      tester,
    ) async {
      final (engine, messaging, api, _) = await open(
        tester,
        body(deleted: true),
      );
      messaging.messages.add(
        const PushMessage(data: {'kind': 'split_deleted', 'splitId': 'e1'}),
      );
      await settle(tester);
      expect(await tester.runAsync(() => engine.txnForSplit('e1')), isNull);
      expect(api.count('GET', split), 1);
    });

    shellTest('a tap on an edited split updates my share', (tester) async {
      final (engine, messaging, _, _) = await open(tester, body());
      messaging.opened.add(
        const PushMessage(
          data: {'kind': 'split_edited', 'splitId': 'e1', 'groupId': flatId},
        ),
      );
      await settle(tester);
      final entry = (await tester.runAsync(
        () => engine.watchLedger().first,
      ))!.single;
      expect(entry.myShare, Paise(40));
    });

    shellTest('a split with no payment behind it is not fetched, and a '
        'failing read never throws', (tester) async {
      final (engine, messaging, api, id) = await open(tester, body());
      await _write(tester, engine.clearSplitShare(id));
      messaging.messages
        ..add(
          const PushMessage(data: {'kind': 'split_edited', 'splitId': 'e1'}),
        )
        ..add(const PushMessage(data: {'kind': 'split_added', 'splitId': 'e1'}))
        ..add(const PushMessage(data: {'kind': 'split_edited'}));
      await settle(tester);
      expect(api.count('GET', split), 0);
      api.on('GET', split, (_) => const FakeReply(500, {'error': 'x'}));
      await _write(
        tester,
        engine.setSplitShare(id, splitId: 'e1', myShare: Paise(1)),
      );
      messaging.messages.add(
        const PushMessage(data: {'kind': 'split_edited', 'splitId': 'e1'}),
      );
      await settle(tester);
      expect(tester.takeException(), isNull);
    });

    for (final (name, reply, left) in [
      ('deleted', FakeReply(200, settlementJson(deleted: true)), 0),
      ('still there', FakeReply(200, settlementJson()), 1),
      ('not found', const FakeReply(404, {'error': 'not_found'}), 1),
      ('a server error', const FakeReply(500, {'error': 'x'}), 1),
      ('offline', null, 1),
    ]) {
      shellTest('opening the app again: a settle-up that is $name', (
        tester,
      ) async {
        final (engine, _, api, id) = await open(tester, body());
        await _write(tester, engine.clearSplitShare(id));
        await _write(
          tester,
          engine.setSettlementLinks('st1', {id: Paise(100)}),
        );
        api.on(
          'GET',
          '/v1/settlements/st1',
          (_) => reply ?? (throw const SocketException('off')),
        );
        await resume(tester);
        expect(
          await tester.runAsync(() => engine.paymentsForSettlement('st1')),
          hasLength(left),
        );
        expect(tester.takeException(), isNull);
      });
    }

    shellTest('opening the app again updates a share someone else changed, '
        'with no push opened (#42)', (tester) async {
      final (engine, _, api, _) = await open(tester, body());
      await resume(tester);
      expect((await myShare(tester, engine))!.value, 40);
      expect(api.count('GET', split), 1);
      // Again straight away: not read again so soon.
      await resume(tester);
      expect(api.count('GET', split), 1);
    });

    shellTest('a split that cannot be read on opening is left as it is (#42)', (
      tester,
    ) async {
      final (engine, _, api, _) = await open(tester, body());
      api.on('GET', split, (_) => throw const SocketException('off'));
      await resume(tester);
      expect((await myShare(tester, engine))!.value, 1);
      expect(tester.takeException(), isNull);
    });

    shellTest('an older answer about a split never writes over a newer one '
        '(#42)', (tester) async {
      Map<String, Object?> at(int minute, int mine) => {
        ...body(),
        'updatedAt': '2026-12-05T10:$minute:00.000Z',
        'shares': [
          {'userId': meId, 'paise': mine},
          {'userId': rohanId, 'paise': 100 - mine},
        ],
      };
      final (engine, messaging, api, _) = await open(tester, at(40, 40));
      const edited = PushMessage(
        data: {'kind': 'split_edited', 'splitId': 'e1'},
      );
      messaging.messages.add(edited);
      await settle(tester);
      api.on('GET', split, (_) => FakeReply(200, at(30, 70)));
      messaging.messages.add(edited);
      await settle(tester);
      expect((await myShare(tester, engine))!.value, 40);
      // A delete is final, whatever its stamp.
      api.on(
        'GET',
        split,
        (_) => FakeReply(200, {...at(20, 70), 'deleted': true}),
      );
      messaging.messages.add(edited);
      await settle(tester);
      expect(await tester.runAsync(() => engine.txnForSplit('e1')), isNull);
    });

    shellTest('a message also reads the people and splits again', (
      tester,
    ) async {
      final (_, messaging, api, _) = await open(tester, body());
      final before = api.count('GET', '/v1/people');
      messaging.messages.add(const PushMessage(data: {'kind': 'invite'}));
      await settle(tester);
      expect(api.count('GET', '/v1/people'), greaterThan(before));
    });

    shellTest('a removed settle-up frees the payment linked to it, on a '
        'message and on a tap', (tester) async {
      final (engine, messaging, _, id) = await open(tester, body());
      await _write(tester, engine.clearSplitShare(id));
      await _write(
        tester,
        engine.setSettlementLink(id, settlementId: 'st9', settled: Paise(1)),
      );
      messaging.messages.add(
        const PushMessage(data: {'kind': 'settlement', 'settlementId': 'st9'}),
      );
      await settle(tester);
      expect(
        await tester.runAsync(() => engine.txnForSettlement('st9')),
        isNull,
      );

      await _write(
        tester,
        engine.setSettlementLink(id, settlementId: 'st8', settled: Paise(1)),
      );
      messaging.opened.add(
        const PushMessage(data: {'kind': 'settlement', 'settlementId': 'st8'}),
      );
      await settle(tester);
      expect(
        await tester.runAsync(() => engine.txnForSettlement('st8')),
        isNull,
      );
    });

    shellTest('a settle-up message with no link here, or no id, changes '
        'nothing and never throws', (tester) async {
      final (engine, messaging, _, id) = await open(tester, body());
      await _write(tester, engine.clearSplitShare(id));
      await _write(
        tester,
        engine.setSettlementLink(id, settlementId: 'st7', settled: Paise(1)),
      );
      messaging.messages
        ..add(const PushMessage(data: {'kind': 'settlement'}))
        ..add(
          const PushMessage(
            data: {'kind': 'settlement', 'settlementId': 'other'},
          ),
        );
      await settle(tester);
      expect(await tester.runAsync(() => engine.txnForSettlement('st7')), id);
      expect(tester.takeException(), isNull);
    });

    shellTest('a message refreshes the balance breakdown and settle-up '
        'lists too', (tester) async {
      final (_, messaging, api, _) = await open(tester, body());
      final breakdown = api.count('GET', '/v1/balances/breakdown');
      messaging.messages.add(const PushMessage(data: {'kind': 'split_added'}));
      await settle(tester);
      expect(
        api.count('GET', '/v1/balances/breakdown'),
        greaterThan(breakdown),
      );
    });
  });
}
