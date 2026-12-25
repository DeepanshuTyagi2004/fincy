import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/auth/entitlement.dart';
import '../../app/premium/purchase_controller.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/frame_tokens.dart';
import '../../app/theme/premium_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/list_row.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_icon_button.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/silk_panel.dart';
import 'plan_facts.dart';
import '../shell/fincy_snack.dart';
import '../../widgets/fincy_scaffold.dart';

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
    final state = ref.watch(purchaseControllerProvider);
    final ent = ref.watch(entitlementProvider);
    final premium = ent.premium;

    final message = switch (state.progress) {
      PurchaseProgress.idle when state.awaiting.isNotEmpty =>
        l10n.paywallAwaiting,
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

    final bought = premium && state.progress == PurchaseProgress.success;
    return Morph(
      fill: true,
      child: KeyedSubtree(
        key: ValueKey(bought),

        child: bought
            ? const _PremiumOn()
            : _offer(context, state, message, failed),
      ),
    );
  }

  Widget _offer(
    BuildContext context,
    PurchaseState state,
    String? message,
    bool failed,
  ) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    final controller = ref.read(purchaseControllerProvider.notifier);
    final premium = ref.watch(entitlementProvider).premium;
    return FincyScaffold(
      body: Column(
        children: [
          Expanded(
            // The close button scrolls with the cover, so nothing slides under
            // a fixed bar and gets cut off.
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(
                left: Space.s12,
                right: Space.s12,
                bottom: Space.s16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: Space.s8),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: KeyedSubtree(
                        key: const ValueKey('premium-back'),
                        child: FincyIconButton(
                          icon: Icons.close_rounded,
                          label: l10n.paywallClose,
                          onPressed: () => context.canPop()
                              ? context.pop()
                              : context.go(Routes.home),
                        ),
                      ),
                    ),
                  ),
                  SilkPanel(
                    child: Builder(
                      builder: (context) {
                        final ink = context.fincyColors.text;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: Space.s48),
                            Semantics(
                              header: true,
                              child: MediaQuery.withClampedTextScaling(
                                maxScaleFactor: FrameTokens.posterMaxScale,
                                child: Text(
                                  l10n.paywallTitle,
                                  style: FincyType.say48.copyWith(color: ink),
                                ),
                              ),
                            ),
                            const SizedBox(height: Space.s16),
                            FeatureTicks(ink: ink),
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  // Nothing is sold to someone who has it.
                  if (premium)
                    Text(
                      l10n.planPremiumBody,
                      textAlign: TextAlign.center,
                      style: text.bodyMedium!.copyWith(color: colors.text),
                    )
                  else ...[
                    _Plans(
                      children: [
                        _PlanOption(
                          key: const ValueKey('plan-yearly'),
                          name: l10n.paywallYearlyName,
                          price: state.priceOf(PremiumPlan.yearly),
                          note: l10n.paywallYearlySave,
                          spoken:
                              '${l10n.paywallYearly(state.priceOf(PremiumPlan.yearly))}'
                              '. ${l10n.paywallYearlyNote}',
                          selected: state.plan == PremiumPlan.yearly,
                          onTap: () => controller.select(PremiumPlan.yearly),
                        ),
                        _PlanOption(
                          key: const ValueKey('plan-monthly'),
                          name: l10n.paywallMonthlyName,
                          price: state.priceOf(PremiumPlan.monthly),
                          note: l10n.paywallMonthlyNote,
                          spoken:
                              '${l10n.paywallMonthly(state.priceOf(PremiumPlan.monthly))}'
                              '. ${l10n.paywallMonthlyNote}',
                          selected: state.plan == PremiumPlan.monthly,
                          onTap: () => controller.select(PremiumPlan.monthly),
                        ),
                      ],
                    ),
                    const SizedBox(height: Space.s12),
                    Text(
                      state.storePrices.isEmpty
                          ? l10n.paywallFallbackNote
                          : l10n.paywallFootnote,
                      textAlign: TextAlign.center,
                      style: text.bodySmall!.copyWith(color: colors.soft),
                    ),
                  ],
                  Wrap(
                    alignment: WrapAlignment.center,
                    children: [
                      FincyButton(
                        key: const ValueKey('paywall-compare'),
                        label: l10n.planCompareLink,
                        kind: FincyButtonKind.text,
                        expand: false,
                        onPressed: () => unawaited(
                          showPlanCompare(
                            context,
                            yearly: state.priceOf(PremiumPlan.yearly),
                            monthly: state.priceOf(PremiumPlan.monthly),
                          ),
                        ),
                      ),
                      FincyButton(
                        key: const ValueKey('paywall-terms'),
                        label: l10n.paywallTerms,
                        kind: FincyButtonKind.text,
                        expand: false,
                        onPressed: () => context.push(Routes.terms),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          FincyBottomBar(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.screen,
                Space.s8,
                Space.screen,
                Space.s8,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Reveal(
                    child: message == null
                        ? null
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Semantics(
                                liveRegion: true,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (state.busy) ...[
                                      ExcludeSemantics(
                                        child:
                                            MediaQuery.disableAnimationsOf(
                                              context,
                                            )
                                            ? Icon(
                                                Icons.hourglass_top_rounded,
                                                size: Sizes.tileIcon,
                                                color: colors.text,
                                              )
                                            : SizedBox.square(
                                                dimension: Sizes.tileIcon,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: PremiumTokens
                                                          .spinnerStroke,
                                                      color: colors.text,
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
                                          color: failed
                                              ? colors.error
                                              : colors.text,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: Space.s12),
                            ],
                          ),
                  ),
                  Morph(
                    child: KeyedSubtree(
                      key: ValueKey(premium),
                      child: premium
                          ? FincyButton(
                              key: const ValueKey('paywall-done'),
                              label: l10n.paywallDone,
                              onPressed: () => context.canPop()
                                  ? context.pop()
                                  : context.go(Routes.home),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                FincyButton(
                                  key: const ValueKey('paywall-buy'),
                                  label: state.trialOffered
                                      ? l10n.paywallStartTrial
                                      : l10n.paywallSubscribe,
                                  onPressed: state.canBuy
                                      ? controller.buy
                                      : null,
                                ),
                                FincyButton(
                                  key: const ValueKey('paywall-restore'),
                                  label: l10n.paywallRestore,
                                  kind: FincyButtonKind.text,
                                  onPressed: state.busy ? null : _restore,
                                ),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Just bought: what is now on, each row leading to it.
class _PremiumOn extends StatelessWidget {
  const _PremiumOn();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    // One for each of [premiumFeatures], in its order.
    const links = [
      (Icons.schedule_rounded, Routes.transactions),
      (Icons.bar_chart_rounded, Routes.trends),
      (Icons.track_changes_rounded, Routes.budgets),
      (Icons.repeat_rounded, Routes.recurring),
      (Icons.call_split_rounded, Routes.splits),
    ];
    final features = premiumFeatures(l10n);
    return FincyScaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(Space.screen),
                children: [
                  const SizedBox(height: Space.s32),
                  Semantics(
                    header: true,
                    liveRegion: true,
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: FrameTokens.posterMaxScale,
                      child: Text(
                        l10n.paywallSuccess,
                        style: FincyType.say48.copyWith(color: colors.text),
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.s24),
                  for (var i = 0; i < features.length; i++)
                    ListRow(
                      icon: links[i].$1,
                      title: features[i],
                      titleMaxLines: null,
                      chevron: true,
                      onTap: () => context.go(links[i].$2),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.screen),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FincyButton(
                    key: const ValueKey('paywall-done'),
                    label: l10n.paywallDone,
                    onPressed: () => context.canPop()
                        ? context.pop()
                        : context.go(Routes.home),
                  ),
                  FincyButton(
                    key: const ValueKey('paywall-manage'),
                    label: l10n.paywallDoneManage,
                    kind: FincyButtonKind.text,
                    onPressed: () => context.push(Routes.settingsOf('plan')),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The two plans side by side, or one under the other at large text.
class _Plans extends StatelessWidget {
  const _Plans({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1) >= TextScaling.stackButtons
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            children.first,
            const SizedBox(height: Space.s8),
            children.last,
          ],
        )
      : IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: children.first),
              const SizedBox(width: Space.s8),
              Expanded(child: children.last),
            ],
          ),
        );
}

/// A plan tile: name, price large, billing note. The chosen one is filled. The whole
/// tile is the target; screen readers hear one selectable button.
class _PlanOption extends StatelessWidget {
  const _PlanOption({
    super.key,
    required this.name,
    required this.price,
    required this.note,
    required this.spoken,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final String price;
  final String note;

  /// The whole tile as one sentence, for screen readers.
  final String spoken;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final ink = selected ? colors.page : colors.text;
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      selected: selected,
      label: spoken,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: selected ? colors.text : colors.page,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.card),
          side: BorderSide(color: colors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(Space.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(name, style: text.titleMedium!.copyWith(color: ink)),
                const SizedBox(height: Space.s8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    price,
                    style: FincyType.say34.copyWith(color: ink),
                  ),
                ),
                const SizedBox(height: Space.s4),
                Text(note, style: text.bodySmall!.copyWith(color: ink)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
