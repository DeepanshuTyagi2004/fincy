import 'dart:async';

import 'package:fincy/app/api/api_providers.dart';
import 'package:fincy/app/api/session_store.dart' show DeviceId;
import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/import_controller.dart' show platformProvider;
import 'package:fincy/app/push.dart';
import 'package:fincy/app/providers.dart' show keyStoreProvider;
import 'package:fincy/features/profile/profile_providers.dart';
import 'package:fincy/features/splits/people_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter/material.dart'
    show BuildContext, Builder, MaterialApp, SizedBox, SnackBar, Switch, Text;
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';
import '../support/profile_harness.dart';
import '../support/shell_harness.dart';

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

class _FakeUi implements PushUi {
  final bodies = <String>[];
  final opens = <(String, String?)>[];

  @override
  void showBody(String body) => bodies.add(body);

  @override
  void open(String route, {String? splitId}) => opens.add((route, splitId));
}

class _Rig {
  _Rig({TargetPlatform platform = TargetPlatform.android}) {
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

Future<void> _drain() => Future<void>.delayed(const Duration(milliseconds: 20));

class _SpyService extends PushService {
  _SpyService(super.ref);

  int asked = 0;

  @override
  Future<void> askOnce() async => asked++;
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
        child: const MaterialApp(
          home: PushPermissionAsk(child: Text('splits tab')),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('splits tab'), findsOneWidget);
    expect(spy.asked, 1);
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
        await rig.service.askOnce();
        expect(rig.messaging.asked, 1);
        expect(await flag(rig), isNotNull);
        expect(
          (rig.puts().single.body! as Map<String, Object?>)['platform'],
          'ios',
        );
        await rig.service.askOnce();
        expect(rig.messaging.asked, 1);
      },
    );

    test('a later run does not ask again', () async {
      final rig = _Rig(platform: TargetPlatform.iOS);
      await rig.harness.keys.write('push_permission_asked', [49]);
      await rig.service.askOnce();
      expect(rig.messaging.asked, 0);
    });

    test('a refusal is remembered and registers nothing', () async {
      final rig = _Rig(platform: TargetPlatform.iOS);
      rig.messaging.allow = false;
      await rig.service.start();
      rig.api.requests.clear();
      await rig.service.askOnce();
      expect(await flag(rig), isNotNull);
      expect(rig.puts(), isEmpty);
    });

    test('a prompt that fails is not remembered', () async {
      final rig = _Rig(platform: TargetPlatform.iOS);
      rig.messaging.permissionThrows = true;
      await rig.service.askOnce();
      expect(await flag(rig), isNull);
    });

    test('Android never asks here', () async {
      final rig = _Rig();
      await rig.service.askOnce();
      expect(rig.messaging.asked, 0);
    });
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
      final sw = tester.widget<Switch>(find.byType(Switch).last);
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
    expect(tester.widget<Switch>(find.byType(Switch).last).value, isTrue);
    await tester.tap(find.text('Split updates'));
    await settleReal(tester);
    final patch = api.requests.singleWhere((r) => r.method == 'PATCH');
    expect(patch.path, '/v1/me');
    expect(patch.body, {'splitPush': false});
    expect(tester.widget<Switch>(find.byType(Switch).last).value, isFalse);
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
    expect(tester.widget<Switch>(find.byType(Switch).last).value, isTrue);
    expect(find.byType(SnackBar), findsOneWidget);
  });
}
