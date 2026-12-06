import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/auth/entitlement.dart';
import '../../app/routes.dart';

/// Gates a Premium feature by behaviour (decision #70): the screen keeps its
/// design, and a tap on a Premium action opens the paywall for a Free user.
/// The plan is read from [entitlementProvider], never from local data.
abstract final class PremiumGate {
  /// True on Premium. On Free this opens the paywall and returns false.
  static bool allowed(BuildContext context, WidgetRef ref) {
    if (ref.read(entitlementProvider).premium) return true;
    context.push(Routes.paywall);
    return false;
  }

  /// Runs [action] on Premium; opens the paywall on Free.
  static void run(BuildContext context, WidgetRef ref, VoidCallback action) {
    if (allowed(context, ref)) action();
  }
}
