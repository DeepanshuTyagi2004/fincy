import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/auth/entitlement.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/full_screen_gate.dart';
import '../../widgets/orb.dart';
import '../../widgets/rings.dart';
import '../../widgets/satellite.dart';
import '../profile/profile_providers.dart';
import 'splits_widgets.dart';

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
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: colors.bg,
      body: FullScreenGate(
        child: centredGate([
          Center(
            child: Rings(
              size: SplitsTokens.blockRings,
              center: Orb(
                id: 'me',
                hue: ref.watch(profileProvider).value?.orbHue,
                size: SplitsTokens.centreOrb,
              ),
              satellites: [
                RingSatellite(
                  angle: SplitsTokens.blockAngleA,
                  ring: 2,
                  child: Satellite(
                    leading: const Icon(Icons.check_rounded),
                    label: l10n.splitsLimitFree,
                  ),
                ),
                RingSatellite(
                  angle: SplitsTokens.blockAngleB,
                  ring: 2,
                  child: Satellite(
                    leading: const Icon(Icons.lock_outline_rounded),
                    label: l10n.splitsLimitWait,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.s24),
          Semantics(
            header: true,
            child: Text(
              l10n.splitsLimitTitle,
              textAlign: TextAlign.center,
              style: text.titleLarge,
            ),
          ),
          const SizedBox(height: Space.s8),
          Text(
            l10n.splitsLimitBody,
            textAlign: TextAlign.center,
            style: text.bodyLarge!.copyWith(color: colors.text2),
          ),
          const SizedBox(height: Space.s24),
          FincyButton(
            kind: FincyButtonKind.outline,
            label: l10n.splitsGoUnlimited,
            onPressed: () => context.push(Routes.paywall),
          ),
          const SizedBox(height: Space.s12),
          FincyButton(
            label: l10n.splitsNotNow,
            kind: FincyButtonKind.secondary,
            onPressed: () => context.pop(),
          ),
        ]),
      ),
    );
  }
}
