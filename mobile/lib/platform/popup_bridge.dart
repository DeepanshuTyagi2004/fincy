import 'package:flutter/services.dart';

/// The popup activity's one native call that is not part of the Pigeon
/// contract (which is shared by every engine): open the app at a route.
/// Android only, answered by `PopupActivity`.
class PopupBridge {
  const PopupBridge([MethodChannel? channel])
    : _channel = channel ?? const MethodChannel(channelName);

  static const channelName = 'com.fincy.fincy/popup';

  final MethodChannel _channel;

  /// Opens Fincy at [route] and closes the popup. The native side opens only
  /// a route it knows (the paywall, a payment's page); any other just opens
  /// the app.
  Future<void> openApp(String route) =>
      _channel.invokeMethod<void>('openApp', route);
}
