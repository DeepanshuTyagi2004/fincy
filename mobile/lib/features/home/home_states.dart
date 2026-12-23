import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/frame_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_wave.dart';

/// Home while the first read runs: what is happening in place of any number.
/// [read] counts the messages read so far, when a read reports it.
class HomeReading extends StatelessWidget {
  const HomeReading({super.key, required this.month, this.read});

  final String month;
  final int? read;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final soft = FincyType.p.copyWith(color: colors.soft);
    return Semantics(
      container: true,
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.s48),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(month, style: soft),
            const SizedBox(height: Space.s8),
            Text(
              l10n.homeReadingTitle,
              style: FincyType.say48.copyWith(color: colors.text),
            ),
            // The wave runs for ever, so it gives way to the words alone.
            if (!MediaQuery.disableAnimationsOf(context)) ...[
              const SizedBox(height: Space.s32),
              const Align(
                alignment: AlignmentDirectional.centerStart,
                child: FincyWave(),
              ),
            ],
            if (read case final read?) ...[
              const SizedBox(height: Space.s12),
              Text(l10n.homeReadingCount(read), style: soft),
            ],
            const SizedBox(height: Space.s16),
            Text(
              l10n.homeReadingWords,
              style: FincyType.body.copyWith(color: colors.soft),
            ),
            const SizedBox(height: Space.s32),
            Text(
              l10n.homeReadingFoot,
              style: FincyType.s.copyWith(color: colors.soft),
            ),
          ],
        ),
      ),
    );
  }
}

/// The ledger could not be read: what is and is not affected, and the retry.
class HomeFailed extends StatelessWidget {
  const HomeFailed({super.key, required this.month, required this.onRetry});

  final String month;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    Widget line(String what, String state, {bool bad = false}) => Semantics(
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: colors.line)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.s16),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: Space.s12,
            children: [
              Text(what, style: FincyType.p.copyWith(color: colors.text)),
              Text(
                state,
                style: FincyType.p.copyWith(
                  color: bad ? colors.error : colors.soft,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: Space.s24),
        Semantics(
          header: true,
          child: Text(
            l10n.homeErrorTitle,
            style: FincyType.say34.copyWith(color: colors.text),
          ),
        ),
        const SizedBox(height: Space.s8),
        Text(
          l10n.homeErrorMessage,
          style: FincyType.p.copyWith(color: colors.soft),
        ),
        const SizedBox(height: Space.s24),
        Divider(height: 1, color: colors.text),
        line(l10n.homeErrorBank, l10n.homeErrorUntouched),
        line(l10n.homeErrorSaved, l10n.homeErrorNotLoading, bad: true),
        line(l10n.homeErrorTotals(month), l10n.homeErrorHidden),
        const SizedBox(height: Space.s32),
        const Spacer(),
        FincyButton(label: l10n.homeErrorRetry, onPressed: onRetry),
        const SizedBox(height: Space.s8),
        FincyButton(
          label: l10n.homeErrorHelp,
          kind: FincyButtonKind.secondary,
          onPressed: () => context.push(Routes.help),
        ),
      ],
    );
  }
}

/// Home with no payment yet, as a poster: the month, what is so, and the next
/// useful step at the foot. [busy] runs the wave while something loads.
class HomeEmpty extends StatelessWidget {
  const HomeEmpty({
    super.key,
    required this.month,
    required this.title,
    required this.message,
    this.actions = const [],
    this.busy = false,
  });

  final String month;
  final String title;
  final String message;
  final List<Widget> actions;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      liveRegion: busy,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: Space.s24),
          Text(month, style: FincyType.say34.copyWith(color: colors.text)),
          const SizedBox(height: Space.s32),
          Semantics(
            header: true,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: FrameTokens.posterMaxScale,
              child: Text(
                title,
                style: FincyType.sized(
                  FincyType.say48,
                  FrameTokens.posterSize,
                ).copyWith(color: colors.text),
              ),
            ),
          ),
          const SizedBox(height: Space.s32),
          const Spacer(),
          if (busy && !MediaQuery.disableAnimationsOf(context)) ...[
            const Align(
              alignment: AlignmentDirectional.centerStart,
              child: FincyWave(),
            ),
            const SizedBox(height: Space.s16),
          ],
          Text(message, style: FincyType.body.copyWith(color: colors.text)),
          for (final (i, action) in actions.indexed) ...[
            SizedBox(height: i == 0 ? Space.s24 : Space.s8),
            action,
          ],
        ],
      ),
    );
  }
}
