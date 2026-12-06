import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_exception.dart';
import 'session_store.dart';

/// JSON over HTTP to the Fincy backend (API v1). Sends the access token, and
/// on a 401 refreshes the session once and retries once. Parallel 401s share
/// one refresh. A refused refresh (including a reused token) signs out.
class ApiClient {
  ApiClient({
    required this.baseUrl,
    required http.Client client,
    required SessionStore sessions,
    required DeviceId device,
    required void Function() onSignedOut,
    this.timeout = const Duration(seconds: 20),
  }) : _http = client,
       _sessions = sessions,
       _device = device,
       _onSignedOut = onSignedOut;

  final Uri baseUrl;
  final Duration timeout;
  final http.Client _http;
  final SessionStore _sessions;
  final DeviceId _device;
  final void Function() _onSignedOut;
  Future<bool>? _refreshing;

  Future<Object?> get(String path) => _send('GET', path);

  Future<Object?> post(String path, {Object? body, bool public = false}) =>
      _send('POST', path, body: body, public: public);

  Future<Object?> patch(String path, {Object? body}) =>
      _send('PATCH', path, body: body);

  Future<Object?> delete(String path, {Object? body}) =>
      _send('DELETE', path, body: body);

  /// Signs in through a public auth endpoint (`/v1/auth/firebase` or
  /// `/v1/auth/truecaller`): adds the device fields, stores the session and
  /// returns the response (`user`, `isNew`, ...).
  Future<Map<String, Object?>> authenticate(
    String path,
    Map<String, Object?> body, {
    required String devicePlatform,
  }) async {
    final res =
        await post(
              path,
              public: true,
              body: {
                ...body,
                'deviceId': await _device.get(),
                'devicePlatform': devicePlatform,
              },
            )
            as Map<String, Object?>;
    await _sessions.write(
      Session(
        accessToken: res['accessToken']! as String,
        refreshToken: res['refreshToken']! as String,
      ),
    );
    return res;
  }

  /// Revokes the refresh token on the server (best effort) and signs out.
  Future<void> signOut() async {
    final session = await _sessions.read();
    if (session != null) {
      try {
        await post(
          '/v1/auth/logout',
          body: {'refreshToken': session.refreshToken},
        );
      } on Object {
        // Offline sign-out still signs out locally.
      }
    }
    await _sessions.clear();
    _onSignedOut();
  }

  Future<Object?> _send(
    String method,
    String path, {
    Object? body,
    bool public = false,
  }) async {
    final used = public ? null : (await _sessions.read())?.accessToken;
    var res = await _once(method, path, body, used);
    if (res.statusCode == 401 && !public) {
      if (!await _refresh(used)) throw const ApiException(401);
      res = await _once(
        method,
        path,
        body,
        (await _sessions.read())?.accessToken,
      );
    }
    return _decode(res);
  }

  Future<http.Response> _once(
    String method,
    String path,
    Object? body,
    String? token,
  ) async {
    final request = http.Request(method, baseUrl.resolve(path))
      ..headers['accept'] = 'application/json';
    if (token != null) request.headers['authorization'] = 'Bearer $token';
    if (body != null) {
      request
        ..headers['content-type'] = 'application/json'
        ..body = jsonEncode(body);
    }
    try {
      return await http.Response.fromStream(
        await _http.send(request).timeout(timeout),
      );
    } on Object {
      throw const ApiException.network();
    }
  }

  Object? _decode(http.Response res) {
    final text = res.body;
    Object? json;
    if (text.isNotEmpty) {
      try {
        json = jsonDecode(text);
      } on FormatException {
        json = null;
      }
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return json;
    throw ApiException(
      res.statusCode,
      code: json is Map<String, Object?> ? json['error'] as String? : null,
    );
  }

  /// One refresh at a time: parallel 401s share the same future.
  Future<bool> _refresh(String? stale) =>
      _refreshing ??= _doRefresh(stale).whenComplete(() => _refreshing = null);

  /// [stale] is the access token the failed request used: when the stored one
  /// differs, another request already refreshed and this one only retries.
  /// Returns false when the session is gone.
  Future<bool> _doRefresh(String? stale) async {
    final session = await _sessions.read();
    if (session == null) {
      await _signedOut();
      return false;
    }
    if (session.accessToken != stale) return true;
    final res = await _once('POST', '/v1/auth/refresh', {
      'refreshToken': session.refreshToken,
      'deviceId': await _device.get(),
    }, null);
    if (res.statusCode == 401) {
      await _signedOut();
      return false;
    }
    final json = _decode(res)! as Map<String, Object?>;
    await _sessions.write(
      Session(
        accessToken: json['accessToken']! as String,
        refreshToken: json['refreshToken']! as String,
      ),
    );
    return true;
  }

  Future<void> _signedOut() async {
    await _sessions.clear();
    _onSignedOut();
  }
}
