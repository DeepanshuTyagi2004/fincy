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
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/first_run_scaffold.dart';
import '../../widgets/glass_panel.dart';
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
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    final slides = [
      (l10n.swipesTitle1, l10n.swipesBody1),
      (l10n.swipesTitle2, l10n.swipesBody2),
      (l10n.swipesTitle3, l10n.swipesBody3),
    ];
    final last = slides.length - 1;
    Widget slide(int i, Widget centre, List<RingSatellite> sats) =>
        FirstRunContent(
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
          body: [
            if (i == 0) ...[
              Text(
                l10n.swipesAlsoSorted,
                style: text.labelLarge!.copyWith(color: colors.text2),
              ),
              const SizedBox(height: Space.s8),
              _AlsoRow(
                l10n.swipesSampleUber,
                l10n.swipesSampleUberMeta,
                l10n.swipesSampleUberAmount,
              ),
              _AlsoRow(
                l10n.swipesSampleBescom,
                l10n.swipesSampleBescomMeta,
                l10n.swipesSampleBescomAmount,
              ),
            ],
          ],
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
                    source: l10n.swipesSmsSource,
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
                      child: SizedBox.square(
                        dimension: Sizes.pageDot,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i == _page ? colors.accent : colors.text3,
                          ),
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
          GlassPanel(
            kind: GlassKind.solid,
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
          GlassPanel(
            kind: GlassKind.solid,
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

/// One more sorted payment under the first page's rings.
class _AlsoRow extends StatelessWidget {
  const _AlsoRow(this.name, this.meta, this.amount);

  final String name;
  final String meta;
  final String amount;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s8),
      child: GlassPanel(
        kind: GlassKind.solid,
        radius: Radii.tile,
        padding: const EdgeInsets.all(Space.s16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: text.titleMedium),
                  Text(
                    meta,
                    style: text.bodySmall!.copyWith(color: colors.text2),
                  ),
                ],
              ),
            ),
            Text(amount, style: text.titleMedium),
          ],
        ),
      ),
    );
  }
}
