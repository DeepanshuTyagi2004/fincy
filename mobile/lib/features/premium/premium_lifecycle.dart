import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/auth/auth_state.dart';
import '../../app/premium/entitlement_controller.dart';
import '../../app/premium/purchase_controller.dart';

/// Keeps Premium current for the whole app: subscribes to the store's
/// purchase stream at start (so a purchase delivered while no paywall is open
/// is still verified and completed) and refreshes the entitlement at start,
/// on resume and after sign-in, and at the same moments recovers an Android
/// purchase the backend never verified. While signed out it only re-clears
/// the cached token.
class PremiumLifecycle extends ConsumerStatefulWidget {
  const PremiumLifecycle({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PremiumLifecycle> createState() => _PremiumLifecycleState();
}

class _PremiumLifecycleState extends ConsumerState<PremiumLifecycle>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ref.read(purchaseControllerProvider);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  void _refresh() {
    final entitlement = ref.read(entitlementControllerProvider.notifier);
    // Signed out there is no session to ask with; clearing again retries a
    // wipe of the last user's token that failed.
    if (ref.read(authStateProvider) is SignedOut) {
      entitlement.clear();
    } else {
      entitlement.refresh();
      ref.read(purchaseControllerProvider.notifier).recover();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authStateProvider, (previous, next) {
      if (previous is SignedOut && next is! SignedOut) _refresh();
    });
    return widget.child;
  }
}
