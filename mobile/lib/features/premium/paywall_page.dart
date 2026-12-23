import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/auth/entitlement.dart';
import '../../app/premium/purchase_controller.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/premium_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/entrance.dart';
import '../../widgets/fincy_button.dart';
import '../shell/fincy_snack.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/orb.dart';
import '../../widgets/rings.dart';
import '../../widgets/satellite.dart';
import 'premium_header.dart';

/// The Premium offer as a full screen (decision #75): yearly and monthly
/// plans with the store's prices, what Premium adds, the 7-day trial button
/// and Restore. Premium itself comes from the backend; this screen only
/// starts the purchase and shows how it went.
class PaywallPage extends ConsumerStatefulWidget {
  const PaywallPage({super.key});

  @override
  ConsumerState<PaywallPage> createState() => _PaywallPageState();
}

class _PaywallPageState extends ConsumerState<PaywallPage> {
  /// A restore has come back, so finding nothing is said.
  bool _restored = false;

  Future<void> _restore() async {
    setState(() => _restored = false);
    await ref.read(purchaseControllerProvider.notifier).restore();
    if (mounted) setState(() => _restored = true);
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(purchaseControllerProvider.notifier).load(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    final state = ref.watch(purchaseControllerProvider);
    final controller = ref.read(purchaseControllerProvider.notifier);
    final ent = ref.watch(entitlementProvider);
    final premium = ent.premium;

    final features = [
      l10n.paywallFeatureHistory,
      l10n.paywallFeatureTrends,
      l10n.paywallFeatureBudgets,
      l10n.paywallFeatureRecurring,
      l10n.paywallFeatureSplits,
    ];
    final message = switch (state.progress) {
      PurchaseProgress.idle when ent.unconfirmed => l10n.paywallUnconfirmed,
      PurchaseProgress.idle =>
        _restored && !premium ? l10n.planRestoreNone : null,
      PurchaseProgress.pending => l10n.paywallPending,
      PurchaseProgress.verifying => l10n.paywallVerifying,
      PurchaseProgress.success => l10n.paywallSuccess,
      PurchaseProgress.cancelled => l10n.paywallCancelled,
      PurchaseProgress.error => l10n.paywallError,
      PurchaseProgress.offline => l10n.paywallOffline,
      PurchaseProgress.owned => l10n.paywallOwned,
      PurchaseProgress.accountLinkMissing => l10n.paywallAccountLinkMissing,
    };
    final failed =
        state.progress == PurchaseProgress.error ||
        state.progress == PurchaseProgress.offline ||
        state.progress == PurchaseProgress.owned ||
        state.progress == PurchaseProgress.accountLinkMissing;

    return FincyScaffold(
      body: Column(
        children: [
          Expanded(
            // The back button scrolls with the hero (prototype), so the orb
            // never slides under a fixed bar and gets cut off.
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(
                left: Space.screen,
                right: Space.screen,
                bottom: Space.s16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const PremiumHeader(padding: PremiumHeader.scrollPadding),
                  Entrance(
                    index: 0,
                    child: Column(
                      children: [
                        Rings(
                          size: PremiumTokens.paywallRings,
                          ringCount: 2,
                          center: Orb(
                            id: 'me',
                            size: PremiumTokens.paywallOrb,
                            label: l10n.paywallTitle,
                          ),
                          satellites: [
                            RingSatellite(
                              angle: PremiumTokens.satelliteAngle,
                              child: Satellite(
                                leading: const Icon(
                                  Icons.bar_chart_rounded,
                                  size: Sizes.pillIcon,
                                ),
                                label: l10n.trendsTitle,
                              ),
                            ),
                            RingSatellite(
                              angle: PremiumTokens.splitsSatelliteAngle,
                              child: Satellite(
                                leading: const Icon(
                                  Icons.safety_divider,
                                  size: Sizes.pillIcon,
                                ),
                                label: l10n.paywallFeatureSplits,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: Space.s8),
                        Semantics(
                          header: true,
                          child: Text(
                            l10n.paywallTitle,
                            textAlign: TextAlign.center,
                            style: text.headlineLarge,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.s16),
                  Entrance(
                    index: 1,
                    child: Column(
                      children: [
                        _PlanOption(
                          key: const ValueKey('plan-yearly'),
                          title: l10n.paywallYearly(
                            state.priceOf(PremiumPlan.yearly),
                          ),
                          note: l10n.paywallYearlyNote,
                          selected: state.plan == PremiumPlan.yearly,
                          onTap: () => controller.select(PremiumPlan.yearly),
                        ),
                        const SizedBox(height: Space.s8),
                        _PlanOption(
                          key: const ValueKey('plan-monthly'),
                          title: l10n.paywallMonthly(
                            state.priceOf(PremiumPlan.monthly),
                          ),
                          note: l10n.paywallMonthlyNote,
                          selected: state.plan == PremiumPlan.monthly,
                          onTap: () => controller.select(PremiumPlan.monthly),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.s16),
                  Entrance(
                    index: 2,
                    child: FincyCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: LitTokens.padX,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (i, f) in features.indexed) ...[
                            if (i > 0) Divider(height: 1, color: colors.line),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: Space.s12,
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ExcludeSemantics(
                                    child: Icon(
                                      Icons.check_rounded,
                                      size: Sizes.tileIcon,
                                      color: colors.accent,
                                    ),
                                  ),
                                  const SizedBox(width: Space.s12),
                                  Expanded(
                                    child: Text(f, style: text.bodyLarge),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  Text(
                    state.storePrices.isEmpty
                        ? l10n.paywallFallbackNote
                        : l10n.paywallFootnote,
                    textAlign: TextAlign.center,
                    style: text.bodySmall!.copyWith(color: colors.text2),
                  ),
                  Center(
                    child: FincyButton(
                      key: const ValueKey('paywall-terms'),
                      label: l10n.paywallTerms,
                      kind: FincyButtonKind.text,
                      expand: false,
                      onPressed: () => context.push(Routes.terms),
                    ),
                  ),
                ],
              ),
            ),
          ),
          FincyCard(
            flatBottom: true,
            padding: const EdgeInsets.fromLTRB(
              Space.screen,
              Space.s12,
              Space.screen,
              Space.s8,
            ),
            child: FincyBottomBar(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (message != null) ...[
                    Semantics(
                      liveRegion: true,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (state.busy) ...[
                            ExcludeSemantics(
                              child: MediaQuery.disableAnimationsOf(context)
                                  ? Icon(
                                      Icons.hourglass_top_rounded,
                                      size: Sizes.tileIcon,
                                      color: colors.accent,
                                    )
                                  : SizedBox.square(
                                      dimension: Sizes.tileIcon,
                                      child: CircularProgressIndicator(
                                        strokeWidth:
                                            PremiumTokens.spinnerStroke,
                                        color: colors.accent,
                                      ),
                                    ),
                            ),
                            const SizedBox(width: Space.s12),
                          ],
                          Flexible(
                            child: Text(
                              message,
                              key: const ValueKey('paywall-message'),
                              textAlign: TextAlign.center,
                              style: text.bodyMedium!.copyWith(
                                color: failed ? colors.error : colors.accent,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: Space.s12),
                  ],
                  if (premium)
                    FincyButton(
                      key: const ValueKey('paywall-done'),
                      label: l10n.paywallDone,
                      onPressed: () => context.canPop()
                          ? context.pop()
                          : context.go(Routes.home),
                    )
                  else ...[
                    FincyButton(
                      key: const ValueKey('paywall-buy'),
                      label: state.trialOffered
                          ? l10n.paywallStartTrial
                          : l10n.paywallSubscribe,
                      onPressed: state.busy ? null : controller.buy,
                    ),
                    FincyButton(
                      key: const ValueKey('paywall-restore'),
                      label: l10n.paywallRestore,
                      kind: FincyButtonKind.text,
                      onPressed: state.busy ? null : _restore,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A plan row: title and billing note with a radio on the right. The whole
/// row is the target; screen readers hear one selectable button.
class _PlanOption extends StatelessWidget {
  const _PlanOption({
    super.key,
    required this.title,
    required this.note,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String note;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      selected: selected,
      label: '$title. $note',
      excludeSemantics: true,
      onTap: onTap,
      child: FincyCard(
        selected: selected,
        onTap: onTap,
        padding: FincyCard.inset,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: text.titleMedium!.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: Space.s4),
                  Text(
                    note,
                    style: text.bodySmall!.copyWith(color: colors.text2),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Space.s12),
            SizedBox.square(
              dimension: PremiumTokens.radio,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? colors.accent : colors.text3,
                    width: PremiumTokens.radioBorder,
                  ),
                ),
                child: selected
                    ? Center(
                        child: SizedBox.square(
                          dimension: PremiumTokens.radioDot,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: colors.accent,
                            ),
                          ),
                        ),
                      )
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
