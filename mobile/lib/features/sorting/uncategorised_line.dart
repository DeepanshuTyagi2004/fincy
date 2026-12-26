import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_icon_button.dart';
import '../../widgets/reveal.dart';
import 'dismissed_today.dart';
import 'period_label.dart';
import 'sorting_providers.dart';

/// The slim warning under a screen header: "N payments left to categorise in
/// Nov 2026" and a Categorise action that opens that period's Full view
/// (#156). It is full width and sits outside the scroll view, so it stays put.
/// At large text the action drops under the message instead of squeezing it.
///
/// Nothing while the count loads, when it fails, or at 0; it watches the
/// count, so it goes away on its own when the last payment is categorised.
/// The cross puts it away on every screen until 12 am
/// ([uncategorisedHiddenProvider]).
class UncategorisedLine extends ConsumerWidget {
  const UncategorisedLine({super.key, required this.period, this.also});

  final QuestionPeriod period;

  /// A second span counted and opened with [period]: Compare's other month.
  final QuestionPeriod? also;

  AsyncValue<int> _count(WidgetRef ref) => switch (also) {
    null => ref.watch(uncategorisedCountProvider(period)),
    final also => ref.watch(pairCountProvider((period: period, also: also))),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = _count(ref);
    // A new period loading: the line stays as it is (no close and reopen on
    // a month change).
    return Reveal(
      loading:
          async.isLoading && !async.hasValue ||
          ref.watch(uncategorisedDismissedProvider).isLoading,
      child: _section(context, ref),
    );
  }

  /// The section, or null while there is nothing to show ([Reveal] opens
  /// and closes it).
  Widget? _section(BuildContext context, WidgetRef ref) {
    final count = _count(ref).value ?? 0;
    if (count == 0 || ref.watch(uncategorisedHiddenProvider)) return null;
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    void open() => context.push(Routes.justPaidIn(period, also));
    final message = Row(
      children: [
        ExcludeSemantics(
          child: Icon(Icons.warning_amber_rounded, color: colors.soft),
        ),
        const SizedBox(width: Space.s12),
        Expanded(
          child: Text(
            l10n.uncategorisedLineMessage(
              count,
              periodsLabel(l10n, period, also),
            ),
            style: FincyType.s.copyWith(color: colors.text),
          ),
        ),
      ],
    );
    final action = Semantics(
      button: true,
      label: l10n.uncategorisedLineAction,
      excludeSemantics: true,
      onTap: open,
      child: InkWell(
        key: const ValueKey('uncategorised-line-action'),
        onTap: open,
        borderRadius: BorderRadius.circular(Radii.control),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Space.minTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s12),
            child: Center(
              widthFactor: 1,
              child: Text(
                l10n.uncategorisedLineAction,
                style: FincyType.s.copyWith(
                  color: colors.text,
                  decoration: TextDecoration.underline,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final dismiss = FincyIconButton(
      key: const ValueKey('uncategorised-line-dismiss'),
      icon: Icons.close_rounded,
      label: l10n.uncategorisedLineDismiss,
      onPressed: () => unawaited(
        ref.read(uncategorisedDismissedProvider.notifier).dismiss(),
      ),
    );
    return Semantics(
      container: true,
      child: DecoratedBox(
        key: const ValueKey('uncategorised-line'),
        decoration: BoxDecoration(color: colors.press),
        child: Padding(
          padding: const EdgeInsetsDirectional.only(
            start: Space.screen,
            end: Space.s8,
            top: Space.s4,
            bottom: Space.s4,
          ),
          child: stackButtons(context)
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(child: message),
                        dismiss,
                      ],
                    ),
                    Align(alignment: Alignment.centerRight, child: action),
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: message),
                    action,
                    dismiss,
                  ],
                ),
        ),
      ),
    );
  }
}
