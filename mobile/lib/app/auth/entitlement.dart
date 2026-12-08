import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../premium/entitlement_controller.dart';

/// What the user has paid for. Free until the backend says otherwise and a
/// device-checked token backs it ([EntitlementController]).
class Entitlement {
  const Entitlement({
    required this.premium,
    this.expiresAt,
    this.source,
    this.unconfirmed = false,
  });

  static const free = Entitlement(premium: false);

  /// Free only because Premium could not be confirmed: a cached token exists
  /// for this user but its offline grace has ended and the backend did not
  /// answer. Screens show a "can't confirm Premium" note, not a plain Free.
  static const unconfirmedFree = Entitlement(premium: false, unconfirmed: true);

  final bool premium;

  /// When the current token stops counting (UTC); null on Free.
  final DateTime? expiresAt;

  /// `store` or `referral`; null on Free or from a cached token.
  final String? source;

  /// See [unconfirmedFree].
  final bool unconfirmed;
}

/// The plan the screens read. Free until a refresh proves otherwise, and Free
/// again once the offline grace ends (SECURITY.md §5.2): paid things fail
/// closed, the user's own data never does.
final entitlementProvider = Provider<Entitlement>(
  (ref) => ref.watch(entitlementControllerProvider),
);
