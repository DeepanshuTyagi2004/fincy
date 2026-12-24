import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/auth/entitlement.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../widgets/full_screen_gate.dart';
import '../../widgets/screen_header.dart';
import 'split_gate.dart';

/// The block screen: the free daily splits are used up (402 `split_limit`).
/// Offers premium; "Not now" goes back without saving.
class LimitPage extends ConsumerWidget {
  const LimitPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Premium bought from here: the limit no longer holds, so leave once the
    // paywall on top of this page is closed.
    if (ref.watch(entitlementProvider).premium &&
        ModalRoute.of(context)!.isCurrent) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted && ModalRoute.of(context)!.isCurrent) context.pop();
      });
    }
    return Scaffold(
      backgroundColor: context.fincyColors.bg,
      body: FullScreenGate(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FincyBackButton(onPressed: () => context.pop()),
              ),
              const SizedBox(height: Space.s48),
              SplitLimitView(
                onPremium: () => context.push(Routes.paywall),
                onNotNow: () => context.pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
