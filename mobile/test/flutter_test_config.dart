import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

/// A store with nothing in it, so a test that mounts the whole app (and its
/// purchase listener) never reaches the real billing plugin, which has no
/// channel here. Tests of the store adapter install their own platform.
class _EmptyStorePlatform extends InAppPurchasePlatform
    with MockPlatformInterfaceMixin {
  @override
  Stream<List<PurchaseDetails>> get purchaseStream => const Stream.empty();
}

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  debugDefaultTargetPlatformOverride = TargetPlatform.fuchsia;
  InAppPurchase.instance; // creates the facade without registering a plugin
  debugDefaultTargetPlatformOverride = null;
  InAppPurchasePlatform.instance = _EmptyStorePlatform();
  await testMain();
}
