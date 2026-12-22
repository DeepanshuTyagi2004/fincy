import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../key_store.dart';

/// The access and refresh tokens of the signed-in user.
class Session {
  const Session({required this.accessToken, required this.refreshToken});

  final String accessToken;
  final String refreshToken;

  /// Whose session this is: the `sub` of the access token (a JWT). Read, not
  /// verified: it is our own stored token. Null when it names no one.
  String? get userId {
    try {
      final payload = base64Url.normalize(accessToken.split('.')[1]);
      final claims = jsonDecode(utf8.decode(base64Url.decode(payload)));
      return (claims as Map<String, Object?>)['sub'] as String?;
    } on Object {
      return null;
    }
  }

  @override
  String toString() => 'Session(redacted)';
}

const _sessionKey = 'session';
const _deviceKey = 'device_id';

/// Keeps the [Session] in secure storage. Nothing stored, or something
/// unreadable, is null (signed out). A key store that fails to read throws:
/// that is transient and must not look like a sign-out.
class SessionStore {
  const SessionStore(this._keys);

  final KeyStore _keys;

  Future<Session?> read() async {
    final raw = await _keys.read(_sessionKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final json = jsonDecode(utf8.decode(raw)) as Map<String, Object?>;
      return Session(
        accessToken: json['accessToken']! as String,
        refreshToken: json['refreshToken']! as String,
      );
    } on Object {
      return null;
    }
  }

  Future<void> write(Session session) => _keys.write(
    _sessionKey,
    utf8.encode(
      jsonEncode({
        'accessToken': session.accessToken,
        'refreshToken': session.refreshToken,
      }),
    ),
  );

  /// Signs out locally. The key store has no delete, so the entry is emptied.
  Future<void> clear() async {
    try {
      await _keys.write(_sessionKey, const []);
    } on Object {
      // Best effort: the in-memory state already says signed out.
    }
  }
}

/// A random id for this install, made once and kept; the server ties refresh
/// tokens to it. A key store that fails to read throws, and the next call
/// reads again: a new id in place of a stored one would sign the user out.
class DeviceId {
  DeviceId(this._keys);

  final KeyStore _keys;
  Future<String>? _cached;

  Future<String> get() async {
    try {
      return await (_cached ??= _load());
    } on Object {
      _cached = null;
      rethrow;
    }
  }

  Future<String> _load() async {
    final raw = await _keys.read(_deviceKey);
    // Never throws: a damaged id must not block sign-in for good.
    if (raw != null && raw.isNotEmpty) {
      return utf8.decode(raw, allowMalformed: true);
    }
    final id = const Uuid().v4();
    try {
      await _keys.write(_deviceKey, utf8.encode(id));
    } on Object {
      // The id lives for this run only; the next start makes another.
    }
    return id;
  }
}
