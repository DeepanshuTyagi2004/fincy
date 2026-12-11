import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart' show stackButtons;
import '../../widgets/reveal.dart';
import 'period_label.dart';
import 'sorting_providers.dart';

/// The slim warning under a screen header: "N left to categorise in Nov 2026"
/// (N cards, as the Full view counts them) and a Categorise action that opens that period's Full view
/// (#156). It is full width and sits outside the scroll view, so it stays put.
/// At large text the action drops under the message instead of squeezing it.
///
/// Nothing while the count loads, when it fails, or at 0; it watches the
/// count, so it goes away on its own when the last payment is categorised.
class UncategorisedLine extends ConsumerWidget {
  const UncategorisedLine({super.key, required this.period});

  final QuestionPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(uncategorisedCountProvider(period));
    // A new period loading: the line stays as it is (no close and reopen on
    // a month change).
    return Reveal(
      loading: async.isLoading && !async.hasValue,
      child: _section(context, ref),
    );
  }

  /// The section, or null while there is nothing to show ([Reveal] opens
  /// and closes it).
  Widget? _section(BuildContext context, WidgetRef ref) {
    final count = ref.watch(uncategorisedCountProvider(period)).value ?? 0;
    if (count == 0) return null;
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final theme = Theme.of(context).textTheme;
    void open() => context.push(Routes.justPaidIn(period));
    final message = Row(
      children: [
        ExcludeSemantics(
          child: Icon(Icons.warning_amber_rounded, color: colors.text2),
        ),
        const SizedBox(width: Space.s12),
        Expanded(
          child: Text(
            l10n.uncategorisedLineMessage(count, periodLabel(l10n, period)),
            style: theme.bodySmall!.copyWith(color: colors.text),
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
        borderRadius: BorderRadius.circular(Radii.button),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Space.minTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s12),
            child: Center(
              widthFactor: 1,
              child: Text(
                l10n.uncategorisedLineAction,
                style: theme.labelLarge!.copyWith(
                  color: colors.accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return Semantics(
      container: true,
      child: DecoratedBox(
        key: const ValueKey('uncategorised-line'),
        decoration: BoxDecoration(
          color: colors.surface2,
          border: Border(bottom: BorderSide(color: colors.line)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.screen,
            vertical: Space.s8,
          ),
          child: stackButtons(context)
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    message,
                    Align(alignment: Alignment.centerRight, child: action),
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: message),
                    action,
                  ],
                ),
        ),
      ),
    );
  }
}
