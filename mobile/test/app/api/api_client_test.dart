import 'dart:async';
import 'dart:io';

import 'package:fincy/app/api/api_exception.dart';
import 'package:fincy/app/api/session_store.dart';
import 'package:fincy/app/key_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/fake_api.dart';

const _fresh = {'accessToken': 'new', 'refreshToken': 'r2', 'expiresIn': 900};

void main() {
  late FakeApi api;
  late ApiHarness h;

  setUp(() {
    api = FakeApi();
    h = ApiHarness(api, session: oldSession);
  });

  void refreshOk() => api.on('POST', '/v1/auth/refresh', (_) {
    return const FakeReply(200, _fresh);
  });

  test('sends the bearer token and decodes JSON', () async {
    api.on('GET', '/v1/me', (_) => const FakeReply(200, {'id': 'u1'}));
    expect(await h.client.get('/v1/me'), {'id': 'u1'});
    expect(api.requests.single.authorization, 'Bearer old');
  });

  test('POST and PATCH and DELETE send JSON bodies; 204 gives null', () async {
    api.on('POST', '/v1/x', (r) => FakeReply(200, r.body));
    api.on('PATCH', '/v1/x', (r) => FakeReply(200, r.body));
    api.on('DELETE', '/v1/x', (_) => const FakeReply(204));
    expect(await h.client.post('/v1/x', body: {'a': 1}), {'a': 1});
    expect(await h.client.patch('/v1/x', body: {'b': 2}), {'b': 2});
    expect(await h.client.delete('/v1/x', body: {'c': 3}), isNull);
    expect(await h.client.delete('/v1/x'), isNull);
  });

  test('public calls send no token and never refresh', () async {
    api.on('POST', '/v1/auth/x', (_) => const FakeReply(401));
    await expectLater(
      h.client.post('/v1/auth/x', public: true),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)),
    );
    expect(api.requests.single.authorization, isNull);
    expect(api.count('POST', '/v1/auth/refresh'), 0);
  });

  test('error responses carry status and code, not the body', () async {
    api.on(
      'POST',
      '/v1/splits',
      (_) => const FakeReply(402, {'error': 'split_limit', 'splitsToday': 5}),
    );
    api.on('GET', '/v1/bad', (_) => const FakeReply(500));
    await expectLater(
      h.client.post('/v1/splits', body: {}),
      throwsA(
        isA<ApiException>()
            .having((e) => e.status, 'status', 402)
            .having((e) => e.code, 'code', 'split_limit')
            .having((e) => e.toString(), 'text', isNot(contains('5'))),
      ),
    );
    await expectLater(
      h.client.get('/v1/bad'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', isNull)),
    );
  });

  test('a body that is not JSON is treated as empty', () async {
    final odd = ApiHarness(
      api,
      http: MockClient((_) async => http.Response('<html>', 502)),
    );
    await expectLater(
      odd.client.get('/v1/me'),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 502)),
    );
  });

  group('offline vs unreachable', () {
    Future<ApiException> failWith(Object error) async {
      final h2 = ApiHarness(api, http: MockClient((_) async => throw error));
      try {
        await h2.client.get('/v1/me');
      } on ApiException catch (e) {
        return e;
      }
      throw StateError('did not throw');
    }

    test('a socket failure is offline', () async {
      final e = await failWith(const SocketException('no route'));
      expect(e.kind, ApiErrorKind.offline);
      expect(e.isNetwork, isTrue);
      expect(e.noAnswer, isTrue);
    });

    test('a ClientException wrapping a socket failure is offline', () async {
      final e = await failWith(
        http.ClientException('SocketException: Failed host lookup'),
      );
      expect(e.kind, ApiErrorKind.offline);
    });

    test('a timeout is unreachable', () async {
      final e = await failWith(TimeoutException('slow'));
      expect(e.kind, ApiErrorKind.unreachable);
      expect(e.isNetwork, isTrue);
      expect(e.noAnswer, isTrue);
    });

    test(
      'a failed TLS handshake or any other failure is unreachable',
      () async {
        expect(
          (await failWith(const HandshakeException('bad cert'))).kind,
          ApiErrorKind.unreachable,
        );
        expect((await failWith(Exception())).kind, ApiErrorKind.unreachable);
      },
    );

    test('a hanging request times out as unreachable', () async {
      final slow = ApiHarness(
        api,
        http: MockClient((_) => Completer<http.Response>().future),
      );
      await expectLater(
        slow.client.get('/v1/me'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.kind,
            'kind',
            ApiErrorKind.unreachable,
          ),
        ),
      );
    });

    test('an answer that stops half way times out as unreachable', () async {
      final body = StreamController<List<int>>()..add([123]);
      addTearDown(body.close);
      final stalled = ApiHarness(
        FakeApi(),
        http: MockClient.streaming(
          (_, _) async => http.StreamedResponse(body.stream, 200),
        ),
      );
      await expectLater(
        stalled.client.get('/v1/x').timeout(const Duration(seconds: 2)),
        throwsA(
          isA<ApiException>().having(
            (e) => e.kind,
            'kind',
            ApiErrorKind.unreachable,
          ),
        ),
      );
    });

    test('a 503 is unreachable but did get an answer', () async {
      api.on('GET', '/v1/me', (_) => const FakeReply(503));
      await expectLater(
        h.client.get('/v1/me'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.kind, 'kind', ApiErrorKind.unreachable)
              .having((e) => e.isNetwork, 'net', true)
              .having((e) => e.noAnswer, 'noAnswer', false),
        ),
      );
    });

    test('a 4xx and a failed session read are neither', () async {
      api.on('GET', '/v1/me', (_) => const FakeReply(404));
      await expectLater(
        h.client.get('/v1/me'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.kind, 'kind', ApiErrorKind.other)
              .having((e) => e.isNetwork, 'net', false),
        ),
      );
      expect(const ApiException.storage().kind, ApiErrorKind.other);
      expect(const ApiException.storage().isNetwork, isFalse);
      // A tear-off builds it at run time, so coverage counts the constructor
      // the same way on every machine (a const call is folded at compile time).
      const make = ApiException.storage;
      expect(make().code, 'storage');
    });
  });

  group('refresh on 401', () {
    test('refreshes once, retries once, stores the new session', () async {
      var calls = 0;
      api.on('GET', '/v1/me', (r) {
        calls++;
        return r.authorization == 'Bearer new'
            ? const FakeReply(200, {'id': 'u1'})
            : const FakeReply(401);
      });
      refreshOk();
      expect(await h.client.get('/v1/me'), {'id': 'u1'});
      expect(calls, 2);
      expect(api.count('POST', '/v1/auth/refresh'), 1);
      final body =
          api.requests.firstWhere((r) => r.path == '/v1/auth/refresh').body!
              as Map;
      expect(body['refreshToken'], 'r1');
      expect(body['deviceId'], isNotEmpty);
      final s = await h.sessions.read();
      expect((s!.accessToken, s.refreshToken), ('new', 'r2'));
      expect(h.signedOut, 0);
    });

    test('only a refused refresh says the session ended', () async {
      api
        ..on('DELETE', '/v1/me', (_) => const FakeReply(401))
        ..on('POST', '/v1/auth/refresh', (_) => const FakeReply(401));
      await expectLater(
        h.client.delete('/v1/me'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.code,
            'code',
            ApiException.sessionEnded,
          ),
        ),
      );
    });

    test('a second 401 after the refresh is an error, no loop', () async {
      api.on('GET', '/v1/me', (_) => const FakeReply(401));
      refreshOk();
      await expectLater(
        h.client.get('/v1/me'),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)),
      );
      expect(api.count('GET', '/v1/me'), 2);
      expect(api.count('POST', '/v1/auth/refresh'), 1);
    });

    test('two parallel 401s make one refresh', () async {
      for (final path in ['/v1/a', '/v1/b']) {
        api.on('GET', path, (r) {
          return r.authorization == 'Bearer new'
              ? FakeReply(200, {'ok': path})
              : const FakeReply(401);
        });
      }
      refreshOk();
      final open = Completer<void>();
      api.gate = open.future;
      final both = Future.wait([h.client.get('/v1/a'), h.client.get('/v1/b')]);
      await Future<void>.delayed(Duration.zero);
      // Both requests are held in flight with the old token.
      expect(api.count('GET', '/v1/a') + api.count('GET', '/v1/b'), 2);
      open.complete();
      expect(await both, [
        {'ok': '/v1/a'},
        {'ok': '/v1/b'},
      ]);
      expect(api.count('POST', '/v1/auth/refresh'), 1);
    });

    test('a 401 after another request refreshed only retries', () async {
      var first = true;
      api.on('GET', '/v1/c', (r) {
        if (first) {
          first = false;
          // Another request refreshed while this one was in flight.
          h.sessions.write(
            const Session(accessToken: 'new', refreshToken: 'r2'),
          );
          return const FakeReply(401);
        }
        return const FakeReply(200, {'ok': true});
      });
      expect(await h.client.get('/v1/c'), {'ok': true});
      expect(api.count('POST', '/v1/auth/refresh'), 0);
    });

    test('a reused or refused refresh token signs out', () async {
      api.on('GET', '/v1/me', (_) => const FakeReply(401));
      api.on(
        'POST',
        '/v1/auth/refresh',
        (_) => const FakeReply(401, {'error': 'refresh_reused'}),
      );
      await expectLater(
        h.client.get('/v1/me'),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)),
      );
      expect(h.signedOut, 1);
      expect(await h.sessions.read(), isNull);
    });

    test('a 401 with no stored session signs out', () async {
      final bare = ApiHarness(api);
      api.on('GET', '/v1/me', (_) => const FakeReply(401));
      await expectLater(
        bare.client.get('/v1/me'),
        throwsA(isA<ApiException>()),
      );
      expect(bare.signedOut, 1);
      expect(api.count('POST', '/v1/auth/refresh'), 0);
    });

    test('signOut during a refresh: tokens are not written back', () async {
      api.on('GET', '/v1/me', (_) => const FakeReply(401));
      api.on('POST', '/v1/auth/logout', (_) => const FakeReply(204));
      final reached = Completer<void>();
      final release = Completer<void>();
      api.on('POST', '/v1/auth/refresh', (_) {
        api.gate = release.future;
        reached.complete();
        return const FakeReply(200, _fresh);
      });
      final pending = h.client
          .get('/v1/me')
          .then<Object?>((v) => v, onError: (_) => 'err');
      await Future<void>.delayed(Duration.zero);
      await reached.future;
      api.gate = null;
      await h.client.signOut();
      release.complete();
      expect(await pending, 'err');
      expect(await h.sessions.read(), isNull);
      expect(h.signedOut, 1);
    });

    test(
      'an unreadable device id is a storage error, never a new id',
      () async {
        final keys = _NoDeviceId(h.keys);
        final c = ApiHarness(api, http: api.client, keys: keys);
        api.on('GET', '/v1/me', (_) => const FakeReply(401));
        final storage = throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'storage'),
        );
        await expectLater(c.client.get('/v1/me'), storage);
        await expectLater(
          c.client.authenticate(
            '/v1/auth/firebase',
            const {},
            devicePlatform: 'android',
          ),
          storage,
        );
        expect(c.signedOut, 0);
        expect(api.count('POST', '/v1/auth/refresh'), 0);
        expect(api.count('POST', '/v1/auth/firebase'), 0);
      },
    );

    test('a transient storage read error keeps the session', () async {
      final flaky = _FlakyKeys(h.keys);
      final c = ApiHarness(api, http: api.client, keys: flaky);
      api.on('GET', '/v1/me', (_) => const FakeReply(200, {'id': 1}));
      flaky.failReads = true;
      await expectLater(
        c.client.get('/v1/me'),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'storage')),
      );
      expect(c.signedOut, 0);
      flaky.failReads = false;
      expect(await c.client.get('/v1/me'), {'id': 1});
      // The same during the refresh step.
      api.on('GET', '/v1/me', (_) {
        flaky.failReads = true;
        return const FakeReply(401);
      });
      await expectLater(
        c.client.get('/v1/me'),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'storage')),
      );
      flaky.failReads = false;
      expect(c.signedOut, 0);
      expect((await c.sessions.read())!.refreshToken, 'r1');
    });

    test('a malformed refresh body is a failure, session kept', () async {
      api.on('GET', '/v1/me', (_) => const FakeReply(401));
      api.on('POST', '/v1/auth/refresh', (_) => const FakeReply(200, {'x': 1}));
      await expectLater(
        h.client.get('/v1/me'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'bad_response'),
        ),
      );
      expect(h.signedOut, 0);
      expect((await h.sessions.read())!.refreshToken, 'r1');
    });

    test('a refresh that cannot be stored is a network error', () async {
      final flaky = _FlakyKeys(h.keys);
      final c = ApiHarness(api, keys: flaky);
      api.on('GET', '/v1/me', (_) => const FakeReply(401));
      api.on('POST', '/v1/auth/refresh', (_) {
        flaky.failWrites = true;
        return const FakeReply(200, _fresh);
      });
      await expectLater(
        c.client.get('/v1/me'),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'storage')),
      );
    });

    test('a non-string error code is ignored', () async {
      api.on('GET', '/v1/x', (_) => const FakeReply(400, {'error': 5}));
      await expectLater(
        h.client.get('/v1/x'),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', isNull)),
      );
    });

    test('a refresh that fails on the network keeps the session', () async {
      api.on('GET', '/v1/me', (_) => const FakeReply(401));
      api.on('POST', '/v1/auth/refresh', (_) => const FakeReply(503));
      await expectLater(
        h.client.get('/v1/me'),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 503)),
      );
      expect(h.signedOut, 0);
      expect((await h.sessions.read())!.refreshToken, 'r1');
    });
  });

  group('authenticate and signOut', () {
    test('authenticate adds device fields and stores the session', () async {
      final bare = ApiHarness(api);
      api.on(
        'POST',
        '/v1/auth/firebase',
        (_) => const FakeReply(200, {..._fresh, 'isNew': true}),
      );
      final res = await bare.client.authenticate('/v1/auth/firebase', {
        'idToken': 't',
      }, devicePlatform: 'android');
      expect(res['isNew'], true);
      final sent = api.requests.single.body! as Map;
      expect(sent['idToken'], 't');
      expect(sent['devicePlatform'], 'android');
      expect(sent['deviceId'], isNotEmpty);
      expect((await bare.sessions.read())!.accessToken, 'new');
    });

    test('signOut revokes the token, clears the session, notifies', () async {
      api.on('POST', '/v1/auth/logout', (_) => const FakeReply(204));
      await h.client.signOut();
      expect((api.requests.single.body! as Map)['refreshToken'], 'r1');
      expect(await h.sessions.read(), isNull);
      expect(h.signedOut, 1);
    });

    test('signOut works offline and with no session', () async {
      final off = ApiHarness(
        api,
        session: oldSession,
        http: MockClient((_) async => throw Exception()),
      );
      await off.client.signOut();
      expect(off.signedOut, 1);
      final bare = ApiHarness(api);
      await bare.client.signOut();
      expect(bare.signedOut, 1);
      expect(api.requests, isEmpty);
    });
  });
}

class _FlakyKeys implements KeyStore {
  _FlakyKeys(this._inner);
  final KeyStore _inner;
  bool failReads = false;
  bool failWrites = false;

  @override
  Future<List<int>?> read(String name) async =>
      failReads ? throw StateError('keystore') : _inner.read(name);

  @override
  Future<void> write(String name, List<int> value) async =>
      failWrites ? throw StateError('keystore') : _inner.write(name, value);
}

class _NoDeviceId extends _FlakyKeys {
  _NoDeviceId(super.inner);

  @override
  Future<List<int>?> read(String name) =>
      name == 'device_id' ? throw StateError('keystore') : super.read(name);
}
