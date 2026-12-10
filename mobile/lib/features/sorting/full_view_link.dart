import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/sorting_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';

/// "Full view" with the expand icon: an accent text action, 48 dp tall. Its
/// key is `{keyPrefix}-full-view`.
class FullViewLink extends StatelessWidget {
  const FullViewLink({super.key, required this.keyPrefix, required this.onTap});

  final String keyPrefix;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    return Semantics(
      button: true,
      label: l10n.justPaidFullView,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        key: ValueKey('$keyPrefix-full-view'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(Radii.small),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: Space.minTarget,
            minWidth: Space.minTarget,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  l10n.justPaidFullView,
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge!.copyWith(color: colors.accent),
                ),
              ),
              const SizedBox(width: Space.s4),
              Icon(
                Icons.open_in_full_rounded,
                size: SortingTokens.fullViewIcon,
                color: colors.accent,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
