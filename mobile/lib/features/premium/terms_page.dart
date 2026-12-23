import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/screen_header.dart';

/// In-app terms: static placeholder text, labelled as such, until the legal
/// text is final. Opened from the paywall.
class TermsPage extends StatelessWidget {
  const TermsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    return FincyScaffold(
      body: Column(
        children: [
          FincyScreenHeader(
            title: l10n.termsTitle,
            backKey: const ValueKey('premium-back'),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                Space.screen,
                Space.s16,
                Space.screen,
                FincyContentInset.of(context) + Space.s16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.termsPlaceholder,
                    style: text.labelLarge!.copyWith(color: colors.soft),
                  ),
                  const SizedBox(height: Space.s12),
                  Text(l10n.termsBody, style: text.bodyLarge),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
