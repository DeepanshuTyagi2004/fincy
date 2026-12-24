import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/screen_header.dart';
import 'patterns_section.dart';

/// Every pattern Fincy noticed, in the same three groups as on Insights (#98).
class PatternsPage extends StatelessWidget {
  const PatternsPage({super.key});

  @override
  Widget build(BuildContext context) => FincyScaffold(
    body: SingleChildScrollView(
      padding: EdgeInsets.only(
        bottom: FincyContentInset.of(context) + Space.s16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FincyScreenHeader(title: AppLocalizations.of(context).patternsTitle),
          const Padding(
            padding: EdgeInsets.all(Space.screen),
            child: PatternsSection(),
          ),
        ],
      ),
    ),
  );
}
