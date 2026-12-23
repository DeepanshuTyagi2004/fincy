import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/auth/auth_state.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/first_run_tokens.dart';
import '../../app/theme/rings_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../app/import_controller.dart' show platformProvider;
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/first_run_scaffold.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/rings.dart';
import '../../widgets/orb.dart';
import 'onboarding_flow.dart';

/// Three swipeable pages that say what Fincy does, before the permissions.
class SwipesPage extends ConsumerStatefulWidget {
  const SwipesPage({super.key});

  @override
  ConsumerState<SwipesPage> createState() => _SwipesPageState();
}

class _SwipesPageState extends ConsumerState<SwipesPage> {
  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _finish() =>
      ref.read(onboardingFlowProvider).advance(OnboardingStep.swipes);

  void _next(int last) {
    if (_page >= last) {
      unawaited(_finish());
      return;
    }
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced) {
      _pages.jumpToPage(_page + 1);
    } else {
      unawaited(
        _pages.nextPage(duration: FincyDurations.m, curve: Curves.easeOut),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    // iPhone has no SMS access: its copy names emails and statements.
    final ios = ref.watch(platformProvider) == TargetPlatform.iOS;
    final slides = [
      (l10n.swipesTitle1, ios ? l10n.swipesBody1Ios : l10n.swipesBody1),
      (l10n.swipesTitle2, l10n.swipesBody2),
      (l10n.swipesTitle3, ios ? l10n.swipesBody3Ios : l10n.swipesBody3),
    ];
    final last = slides.length - 1;
    // Each page: rings and copy, then a small heading over two sample rows,
    // so no page shows a hole above the dots.
    final rows = [
      (
        l10n.swipesAlsoSorted,
        [
          _AlsoRow(
            l10n.swipesSampleUber,
            l10n.swipesSampleUberMeta,
            amount: l10n.swipesSampleUberAmount,
          ),
          _AlsoRow(
            l10n.swipesSampleBescom,
            l10n.swipesSampleBescomMeta,
            amount: l10n.swipesSampleBescomAmount,
          ),
        ],
      ),
      (
        l10n.swipesOwedHead,
        [
          _AlsoRow(
            l10n.firstRunSampleFriend,
            l10n.swipesSampleDinner,
            amount: l10n.firstRunSampleFriendAmount,
          ),
          _AlsoRow(
            l10n.firstRunSampleFriend2,
            l10n.swipesSampleCab,
            amount: l10n.firstRunSampleFriendAmount,
          ),
        ],
      ),
      (
        l10n.swipesPrivacyHead,
        [
          _AlsoRow(
            l10n.swipesPrivacyRead,
            l10n.swipesPrivacyReadBody,
            icon: Icons.smartphone_outlined,
          ),
          _AlsoRow(
            l10n.swipesPrivacyHide,
            l10n.swipesPrivacyHideBody,
            icon: Icons.visibility_off_outlined,
          ),
        ],
      ),
    ];
    Widget slide(int i, Widget centre, List<RingSatellite> sats) =>
        FirstRunContent(
          pinHero: true,
          hero: FirstRunHero(
            title: slides[i].$1,
            subtitle: slides[i].$2,
            rings: Rings(
              animate: ref.watch(ambientMotionProvider),
              size: FirstRunTokens.swipeRings,
              ringCount: RingTokens.minCount,
              center: FittedBox(child: centre),
              satellites: sats,
            ),
          ),
          body: [FirstRunLabel(rows[i].$1), ...rows[i].$2],
        );
    return FincyScaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: PageView(
              controller: _pages,
              onPageChanged: (i) => setState(() => _page = i),
              children: [
                slide(
                  0,
                  _SmsToPayment(
                    source: ios
                        ? l10n.swipesSmsSourceIos
                        : l10n.swipesSmsSource,
                    time: l10n.swipesSmsTime,
                    sms: l10n.swipesSmsText,
                    payee: l10n.firstRunSampleSpend,
                    meta: l10n.swipesParsedMeta,
                    amount: l10n.firstRunSampleSpendAmount,
                  ),
                  [
                    firstRunSatellite(
                      FirstRunTokens.swipeCategoryAngles[0],
                      l10n.swipesCatFuel,
                    ),
                    firstRunSatellite(
                      FirstRunTokens.swipeCategoryAngles[1],
                      l10n.swipesCatTravel,
                    ),
                    firstRunSatellite(
                      FirstRunTokens.swipeCategoryAngles[2],
                      l10n.swipesCatShopping,
                    ),
                    firstRunSatellite(
                      FirstRunTokens.swipeCategoryAngles[3],
                      l10n.swipesCatBills,
                    ),
                  ],
                ),
                slide(
                  1,
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final (n, id) in ['rohan', 'priya', 'kabir'].indexed)
                        Align(
                          widthFactor: n == 0 ? 1 : FirstRunTokens.orbOverlap,
                          child: Orb(
                            id: id,
                            size: FirstRunTokens.swipeOrbSmall,
                          ),
                        ),
                    ],
                  ),
                  [
                    firstRunSatellite(
                      FirstRunTokens.swipeSplitAngles[0],
                      l10n.firstRunSampleSplit,
                    ),
                    firstRunSatellite(
                      FirstRunTokens.swipeSplitAngles[1],
                      l10n.firstRunSampleFriend,
                      value: l10n.firstRunSampleFriendAmount,
                    ),
                    firstRunSatellite(
                      FirstRunTokens.swipeSplitAngles[2],
                      l10n.firstRunSampleFriend2,
                      value: l10n.firstRunSampleFriendAmount,
                    ),
                  ],
                ),
                slide(
                  2,
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      const Orb(
                        id: 'guest',
                        size: FirstRunTokens.swipeOrbPrivacy,
                      ),
                      Icon(
                        Icons.shield_outlined,
                        size: Sizes.tileIcon,
                        color: colors.accent,
                      ),
                    ],
                  ),
                  [
                    firstRunSatellite(
                      FirstRunTokens.swipePrivacyAngles[0],
                      l10n.swipesOnPhone,
                      teal: true,
                    ),
                    firstRunSatellite(
                      FirstRunTokens.swipePrivacyAngles[1],
                      l10n.swipesAmountsHidden,
                    ),
                    firstRunSatellite(
                      FirstRunTokens.swipePrivacyAngles[2],
                      l10n.swipesNeverUploaded,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Semantics(
            label: l10n.swipesPage(_page + 1, slides.length),
            child: ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < slides.length; i++)
                    Padding(
                      padding: const EdgeInsets.all(Space.s4),
                      child: AnimatedContainer(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : FincyDurations.s,
                        curve: FincyCurves.standard,
                        width: i == _page
                            ? FirstRunTokens.pageDotActive
                            : Sizes.pageDot,
                        height: Sizes.pageDot,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(Radii.pill),
                          color: i == _page ? colors.accent : colors.text3,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(Space.screen),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FincyButton(
                  label: _page == last ? l10n.swipesDone : l10n.swipesNext,
                  onPressed: () => _next(last),
                ),
                const SizedBox(height: Space.s12),
                FincyButton(
                  label: l10n.swipesSkip,
                  kind: FincyButtonKind.text,
                  onPressed: () => unawaited(_finish()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The first page's centre: a bank SMS and the payment Fincy makes of it.
class _SmsToPayment extends StatelessWidget {
  const _SmsToPayment({
    required this.source,
    required this.time,
    required this.sms,
    required this.payee,
    required this.meta,
    required this.amount,
  });

  final String source;
  final String time;
  final String sms;
  final String payee;
  final String meta;
  final String amount;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    return SizedBox(
      width: FirstRunTokens.swipeCardWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FincyCard(
            radius: Radii.small,
            padding: const EdgeInsets.all(Space.s12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        source,
                        style: text.labelSmall!.copyWith(color: colors.text3),
                      ),
                    ),
                    Flexible(
                      child: Text(
                        time,
                        textAlign: TextAlign.end,
                        style: text.labelSmall!.copyWith(color: colors.text3),
                      ),
                    ),
                  ],
                ),
                Text(sms, style: text.bodySmall),
              ],
            ),
          ),
          ExcludeSemantics(
            child: Icon(
              Icons.keyboard_arrow_down,
              size: Sizes.tileIcon,
              color: colors.accent,
            ),
          ),
          FincyCard(
            radius: Radii.small,
            padding: const EdgeInsets.all(Space.s12),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: Icon(
                    Icons.restaurant_outlined,
                    size: Sizes.tileIcon,
                    color: colors.accent,
                  ),
                ),
                const SizedBox(width: Space.s8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(payee, style: text.titleSmall),
                      Text(
                        meta,
                        style: text.labelSmall!.copyWith(color: colors.text2),
                      ),
                    ],
                  ),
                ),
                Text(amount, style: text.titleSmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A sample row under a page's rings: a dot (or [icon]), the name and a
/// detail after a middle dot, and the [amount] at the end (teal when money
/// comes in).
class _AlsoRow extends StatelessWidget {
  const _AlsoRow(this.name, this.meta, {this.amount, this.icon});

  final String name;
  final String meta;
  final String? amount;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    final amount = this.amount;
    final icon = this.icon;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s8),
      child: FincyCard(
        radius: Radii.pill,
        padding: const EdgeInsets.symmetric(
          horizontal: Space.s16,
          vertical: Space.s12,
        ),
        child: Row(
          children: [
            ExcludeSemantics(
              child: icon == null
                  ? SizedBox.square(
                      dimension: Sizes.badgeDot,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors.text3,
                        ),
                      ),
                    )
                  : Icon(icon, size: Sizes.pillIcon, color: colors.accent),
            ),
            const SizedBox(width: Space.s12),
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: name,
                  style: text.titleMedium,
                  children: [
                    TextSpan(
                      text: ' · $meta',
                      style: text.bodyMedium!.copyWith(color: colors.text2),
                    ),
                  ],
                ),
              ),
            ),
            if (amount != null) ...[
              const SizedBox(width: Space.s8),
              Text(
                amount,
                style: text.titleMedium!.copyWith(
                  color: amount.startsWith('+') ? colors.accent : null,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
