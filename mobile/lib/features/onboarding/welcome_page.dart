import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/frame_tokens.dart';
import '../../app/import_controller.dart';
import '../../app/onboarding_flag.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/first_run_tokens.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/month_wave.dart';
import '../../widgets/control_tap.dart';
import '../../widgets/app_tile.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/first_run_scaffold.dart';
import '../../widgets/silk.dart';

/// First screen of a first run. On Android it leads to the SMS disclosure; on
/// iPhone there is no SMS step, so it ends the onboarding.
class WelcomePage extends ConsumerWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final ios = ref.watch(platformProvider) == TargetPlatform.iOS;
    Future<void> next() async {
      if (!ios) {
        await context.push('/onboarding/sms');
        return;
      }
      await markOnboarded(ref.read(keyStoreProvider));
      if (context.mounted) context.go('/home');
    }

    return FincyScaffold(
      body: LayoutBuilder(
        builder: (context, box) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Expanded(child: _Example()),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: box.maxHeight * FirstRunTokens.actionsMaxShare,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.screen,
                  Space.s16,
                  Space.screen,
                  Space.s24,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Flexible(
                      child: SingleChildScrollView(
                        child: FirstRunText(
                          ios ? l10n.welcomeBodyIos : l10n.welcomeBody,
                        ),
                      ),
                    ),
                    const SizedBox(height: Space.s16),
                    FincyButton(
                      label: l10n.welcomeContinue,
                      onPressed: () => next(),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Each example day's own spending, from the running totals.
List<WavePayment> _exampleDaysSpent() {
  const totals = FirstRunTokens.exampleMonthPaise;
  return [
    for (final (i, total) in totals.indexed)
      WavePayment(day: i + 1, paise: total - (i == 0 ? 0 : totals[i - 1])),
  ];
}

/// The silk that fills the top: the headline and a month adding up. Nobody has
/// signed in here, so the figures are made up and labelled as an example.
class _Example extends StatelessWidget {
  const _Example();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    const ink = FirstRunSilkCard.ink;
    final soft = FirstRunSilkCard.soft;
    final line = ink.withValues(alpha: FirstRunTokens.silkLine);
    final rows = [
      (l10n.welcomeExampleCab, l10n.welcomeExampleCabAmount),
      (l10n.welcomeExamplePower, l10n.welcomeExamplePowerAmount),
      (l10n.welcomeExampleTea, l10n.welcomeExampleTeaAmount),
      (l10n.welcomeExampleGroceries, l10n.welcomeExampleGroceriesAmount),
    ];
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        // Under the status bar too.
        Positioned(
          top: -FincyContentInset.topOf(context),
          left: 0,
          right: 0,
          bottom: 0,
          child: const Silk(pigment: Pigments.brass, flowing: true),
        ),
        SingleChildScrollView(
          padding: const EdgeInsets.all(Space.screen),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const FirstRunWordmark(color: ink),
              const SizedBox(height: Space.s24),
              Semantics(
                header: true,
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: FrameTokens.posterMaxScale,
                  child: Text(
                    l10n.welcomeTitle,
                    style: FincyType.say48.copyWith(color: ink),
                  ),
                ),
              ),
              const SizedBox(height: Space.s24),
              Text(
                l10n.welcomeExample,
                style: FincyType.s.copyWith(
                  color: ink,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: Space.s8),
              Text(
                l10n.welcomeExampleTotal,
                style: FincyType.s.copyWith(color: soft),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: FrameTokens.posterMaxScale,
                  child: Text(
                    l10n.welcomeExampleAmount,
                    style: FincyType.n60.copyWith(color: ink),
                  ),
                ),
              ),
              const SizedBox(height: Space.s12),
              for (final (name, amount) in rows)
                Container(
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: line)),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: Space.s4),
                  child: Row(
                    children: [
                      FincyAppTile.initial(
                        name,
                        background: ink,
                        color: context.fincyColors.ask,
                      ),
                      const SizedBox(width: Space.s12),
                      Expanded(
                        child: Text(
                          name,
                          style: FincyType.body.copyWith(color: ink),
                        ),
                      ),
                      const SizedBox(width: Space.s8),
                      Text(
                        amount,
                        style: FincyType.amount.copyWith(color: ink),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: Space.s8),
              // The example month adding up to the total above: a picture.
              ExcludeSemantics(
                child: IgnorePointer(
                  child: OnAskCard(
                    child: MonthWave(
                      days: FirstRunTokens.exampleDays,
                      today: FirstRunTokens.exampleMonthPaise.length,
                      height: FirstRunTokens.exampleWave,
                      inset: 0,
                      payments: _exampleDaysSpent(),
                      onPicked: (_) {},
                      semanticsLabel: l10n.welcomeExample,
                      dayLabel: (_) => '',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
