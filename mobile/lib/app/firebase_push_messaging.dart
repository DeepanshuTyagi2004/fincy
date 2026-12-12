import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'push.dart';

/// `firebase_messaging`. Firebase starts on first use; without the owner's
/// config files that fails, and every call then does nothing.
class FirebasePushMessaging implements PushMessaging {
  Future<FirebaseMessaging?>? _messaging;

  Future<FirebaseMessaging?> _start() => _messaging ??= () async {
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      return FirebaseMessaging.instance;
    } on Object {
      return null;
    }
  }();

  PushMessage _message(RemoteMessage m) =>
      PushMessage.fromRaw(m.notification?.body, m.data);

  Stream<T> _stream<T>(Stream<T> Function(FirebaseMessaging m) pick) async* {
    final m = await _start();
    if (m != null) yield* pick(m);
  }

  @override
  Future<bool> requestPermission() async {
    final m = await _start();
    if (m == null) return false;
    final s = await m.requestPermission();
    return s.authorizationStatus == AuthorizationStatus.authorized ||
        s.authorizationStatus == AuthorizationStatus.provisional;
  }

  @override
  // The backend sends to FCM registration tokens, not installation ids, so the
  // token API stays (the newer register() API hands out installation ids).
  // ignore: deprecated_member_use
  Future<String?> token() async => (await _start())?.getToken();

  @override
  // ignore: deprecated_member_use
  Stream<String> get onTokenRefresh => _stream((m) => m.onTokenRefresh);

  @override
  Stream<PushMessage> get onMessage =>
      _stream((_) => FirebaseMessaging.onMessage).map(_message);

  @override
  Stream<PushMessage> get onOpened =>
      _stream((_) => FirebaseMessaging.onMessageOpenedApp).map(_message);

  @override
  Future<PushMessage?> initialMessage() async {
    final m = (await _start())?.getInitialMessage();
    final message = m == null ? null : await m;
    return message == null ? null : _message(message);
  }

  @override
  Future<void> deleteToken() async {
    // ignore: deprecated_member_use
    await (await _start())?.deleteToken();
  }
}
