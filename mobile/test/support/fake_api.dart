import 'dart:convert';

import 'package:fincy/app/api/api_client.dart';
import 'package:fincy/app/api/session_store.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:fincy/app/key_store.dart';

import 'memory_key_store.dart';

/// One request the fake backend saw.
class SeenRequest {
  SeenRequest(this.method, this.path, this.authorization, this.body);
  final String method;
  final String path;
  final String? authorization;
  final Object? body;
}

/// A scripted answer: status plus a JSON body (or none).
class FakeReply {
  const FakeReply(this.status, [this.json]);
  final int status;
  final Object? json;
}

typedef FakeHandler = FakeReply Function(SeenRequest request);

/// The backend, faked at the HTTP edge: routes by `METHOD path`, records every
/// request. A route with a list of replies answers them in order, then keeps
/// the last. Unknown routes answer 404.
class FakeApi {
  FakeApi() {
    client = MockClient((req) async {
      final seen = SeenRequest(
        req.method,
        req.url.path,
        req.headers['authorization'],
        req.body.isEmpty ? null : jsonDecode(req.body),
      );
      requests.add(seen);
      final handler = _routes['${req.method} ${req.url.path}'];
      final reply = handler == null
          ? const FakeReply(404, {'error': 'not_found'})
          : handler(seen);
      // Held after the handler ran, so a handler may set the gate for itself.
      if (gate != null) await gate;
      return http.Response(
        reply.json == null ? '' : jsonEncode(reply.json),
        reply.status,
        // Like Express: JSON is UTF-8 (the masked phone has bullets).
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
  }

  late final MockClient client;
  final requests = <SeenRequest>[];
  final _routes = <String, FakeHandler>{};

  /// When set, every request waits for it; lets a test hold requests so they
  /// overlap.
  Future<void>? gate;

  void on(String method, String path, FakeHandler handler) =>
      _routes['$method $path'] = handler;

  /// Replies in order, then repeats the last.
  void reply(String method, String path, List<FakeReply> replies) {
    var i = 0;
    on(method, path, (_) => replies[i < replies.length ? i++ : i - 1]);
  }

  int count(String method, String path) =>
      requests.where((r) => r.method == method && r.path == path).length;
}

/// A client wired to [api] with a stored session; `signedOut` counts calls
/// of the sign-out callback.
class ApiHarness {
  ApiHarness(this.api, {Session? session, http.Client? http, KeyStore? keys}) {
    this.keys = keys ?? MemoryKeyStore();
    if (session != null) {
      this.keys.write('session', _encode(session));
    }
    client = ApiClient(
      baseUrl: Uri.parse('https://api.test'),
      client: http ?? api.client,
      sessions: sessions,
      device: DeviceId(this.keys),
      onSignedOut: () => signedOut++,
      timeout: const Duration(seconds: 1),
    );
  }

  final FakeApi api;
  late final KeyStore keys;
  late final sessions = SessionStore(keys);
  late final ApiClient client;
  int signedOut = 0;
}

List<int> _encode(Session s) => utf8.encode(
  jsonEncode({'accessToken': s.accessToken, 'refreshToken': s.refreshToken}),
);

/// An access token shaped like the server's: a JWT whose `sub` is the user.
String accessTokenFor(String userId) =>
    'h.${base64Url.encode(utf8.encode(jsonEncode({'sub': userId}))).replaceAll('=', '')}.s';

const oldSession = Session(accessToken: 'old', refreshToken: 'r1');
