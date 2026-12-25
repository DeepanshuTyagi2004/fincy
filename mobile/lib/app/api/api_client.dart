import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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

  /// Bumped by every sign-out; a refresh that began earlier stores nothing.
  int _epoch = 0;

  Future<Object?> get(String path) => _send('GET', path);

  Future<Object?> post(String path, {Object? body, bool public = false}) =>
      _send('POST', path, body: body, public: public);

  Future<Object?> put(String path, {Object? body}) =>
      _send('PUT', path, body: body);

  Future<Object?> patch(String path, {Object? body}) =>
      _send('PATCH', path, body: body);

  Future<Object?> delete(String path, {Object? body}) =>
      _send('DELETE', path, body: body);

  /// Sends [bytes] as the raw body (such as an image) with [contentType] and
  /// any extra [headers]; returns the decoded JSON answer.
  Future<Object?> postBytes(
    String path,
    Uint8List bytes, {
    required String contentType,
    Map<String, String> headers = const {},
  }) async => _decode(
    await _sendRaw(
      'POST',
      path,
      bytes: bytes,
      headers: {...headers, 'content-type': contentType},
    ),
  );

  /// A binary answer (such as an image).
  Future<Uint8List> getBytes(String path) async {
    final res = await _sendRaw('GET', path, accept: '*/*');
    if (res.statusCode < 200 || res.statusCode >= 300) _decode(res);
    return res.bodyBytes;
  }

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
                'deviceId': await _deviceId(),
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
    _epoch++;
    Session? session;
    try {
      session = await _sessions.read();
    } on Object {
      // Unreadable: still sign out locally below.
    }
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
    await _signedOut();
  }

  Future<Session?> _session() async {
    try {
      return await _sessions.read();
    } on Object {
      throw const ApiException.storage();
    }
  }

  Future<String> _deviceId() async {
    try {
      return await _device.get();
    } on Object {
      throw const ApiException.storage();
    }
  }

  Future<Object?> _send(
    String method,
    String path, {
    Object? body,
    bool public = false,
  }) async => _decode(await _sendRaw(method, path, body: body, public: public));

  /// The response after the one refresh-and-retry on a 401.
  Future<http.Response> _sendRaw(
    String method,
    String path, {
    Object? body,
    Uint8List? bytes,
    Map<String, String> headers = const {},
    String accept = 'application/json',
    bool public = false,
  }) async {
    final used = public ? null : (await _session())?.accessToken;
    var res = await _once(method, path, body, used, bytes, headers, accept);
    if (res.statusCode == 401 && !public) {
      if (!await _refresh(used)) throw const ApiException(401);
      res = await _once(
        method,
        path,
        body,
        (await _session())?.accessToken,
        bytes,
        headers,
        accept,
      );
    }
    return res;
  }

  Future<http.Response> _once(
    String method,
    String path,
    Object? body,
    String? token, [
    Uint8List? bytes,
    Map<String, String> headers = const {},
    String accept = 'application/json',
  ]) async {
    final request = http.Request(method, baseUrl.resolve(path))
      ..headers['accept'] = accept
      ..headers.addAll(headers);
    if (token != null) request.headers['authorization'] = 'Bearer $token';
    if (bytes != null) {
      request.bodyBytes = bytes;
    } else if (body != null) {
      request
        ..headers['content-type'] = 'application/json'
        ..body = jsonEncode(body);
    }
    try {
      final res = await _http.send(request).timeout(timeout);
      // An answer can stop half way too: each part gets the same time.
      final answer = http.ByteStream(res.stream.timeout(timeout));
      return http.Response.bytes(
        await answer.toBytes(),
        res.statusCode,
        headers: res.headers,
      );
    } on Object catch (e) {
      throw _isOffline(e)
          ? const ApiException.offline()
          : const ApiException.unreachable();
    }
  }

  /// No connection (socket, DNS), as against a timeout or a failed TLS
  /// handshake. `package:http` wraps a socket failure in a `ClientException`,
  /// so its message is read as well.
  static bool _isOffline(Object e) =>
      e is SocketException ||
      (e is http.ClientException && e.message.contains('SocketException'));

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
      code: json is Map<String, Object?> && json['error'] is String
          ? json['error']! as String
          : null,
      settlementId:
          json is Map<String, Object?> && json['settlementId'] is String
          ? json['settlementId']! as String
          : null,
    );
  }

  /// One refresh at a time: parallel 401s share the same future.
  Future<bool> _refresh(String? stale) =>
      _refreshing ??= _doRefresh(stale).whenComplete(() => _refreshing = null);

  /// [stale] is the access token the failed request used: when the stored one
  /// differs, another request already refreshed and this one only retries.
  /// Returns false when the session is gone.
  Future<bool> _doRefresh(String? stale) async {
    final epoch = _epoch;
    final session = await _session();
    if (session == null) {
      await _signedOut();
      return false;
    }
    if (session.accessToken != stale) return true;
    final res = await _once('POST', '/v1/auth/refresh', {
      'refreshToken': session.refreshToken,
      'deviceId': await _deviceId(),
    }, null);
    // Signed out while the refresh was in flight: store nothing.
    if (epoch != _epoch) return false;
    if (res.statusCode == 401) {
      await _signedOut();
      return false;
    }
    final json = _decode(res);
    final Session fresh;
    if (json is Map<String, Object?> &&
        json['accessToken'] is String &&
        json['refreshToken'] is String) {
      fresh = Session(
        accessToken: json['accessToken']! as String,
        refreshToken: json['refreshToken']! as String,
      );
    } else {
      throw const ApiException(502, code: 'bad_response');
    }
    try {
      await _sessions.write(fresh);
    } on Object {
      throw const ApiException.storage();
    }
    return true;
  }

  Future<void> _signedOut() async {
    _epoch++;
    await _sessions.clear();
    _onSignedOut();
  }
}
