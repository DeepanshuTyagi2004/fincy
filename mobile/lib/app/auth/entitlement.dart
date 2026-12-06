import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the user has paid for. A stub until the premium task: everyone is on
/// the Free plan.
class Entitlement {
  const Entitlement({required this.premium});

  static const free = Entitlement(premium: false);

  final bool premium;
}

final entitlementProvider = Provider<Entitlement>((ref) => Entitlement.free);
