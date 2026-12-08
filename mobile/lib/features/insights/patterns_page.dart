import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_scaffold.dart';
import '../premium/premium_header.dart';
import 'patterns_section.dart';

/// Every pattern Fincy noticed, in the same three groups as on Insights (#98).
class PatternsPage extends StatelessWidget {
  const PatternsPage({super.key});

  @override
  Widget build(BuildContext context) => FincyScaffold(
    body: SingleChildScrollView(
      padding: EdgeInsets.only(
        left: Space.screen,
        right: Space.screen,
        bottom: FincyContentInset.of(context) + Space.s16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PremiumHeader(
            title: AppLocalizations.of(context).patternsTitle,
            padding: PremiumHeader.scrollPadding,
          ),
          const SizedBox(height: Space.s16),
          const PatternsSection.all(),
        ],
      ),
    ),
  );
}
