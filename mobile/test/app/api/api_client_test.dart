import 'package:fincy/app/api/api_exception.dart';
import 'package:fincy/app/api/session_store.dart';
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

  test('no response is a network error', () async {
    final off = ApiHarness(
      api,
      http: MockClient((_) async => throw Exception()),
    );
    await expectLater(
      off.client.get('/v1/me'),
      throwsA(isA<ApiException>().having((e) => e.isNetwork, 'network', true)),
    );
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
      api.on('GET', '/v1/a', (r) {
        return r.authorization == 'Bearer new'
            ? const FakeReply(200, {'ok': 'a'})
            : const FakeReply(401);
      });
      api.on('GET', '/v1/b', (r) {
        return r.authorization == 'Bearer new'
            ? const FakeReply(200, {'ok': 'b'})
            : const FakeReply(401);
      });
      refreshOk();
      final results = await Future.wait([
        h.client.get('/v1/a'),
        h.client.get('/v1/b'),
      ]);
      expect(results, [
        {'ok': 'a'},
        {'ok': 'b'},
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
