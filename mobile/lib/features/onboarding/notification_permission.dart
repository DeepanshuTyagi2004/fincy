import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The system notification permission. The platform boundary; tests fake it.
abstract interface class NotificationPermission {
  /// Shows the system prompt (Android 13+ and iPhone) and returns whether
  /// notifications are allowed afterwards. Never throws.
  Future<bool> request();

  /// Whether notifications are allowed now, without asking. Never throws.
  Future<bool> isGranted();
}

/// Used until the platform one is provided: not granted.
class UnavailableNotificationPermission implements NotificationPermission {
  const UnavailableNotificationPermission();

  @override
  Future<bool> request() async => false;

  @override
  Future<bool> isGranted() async => false;
}

final notificationPermissionProvider = Provider<NotificationPermission>(
  (ref) => const UnavailableNotificationPermission(),
);
