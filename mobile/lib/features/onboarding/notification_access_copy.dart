import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_card.dart';
import 'sms_disclosure_page.dart' show DisclosurePoint;

/// What notification access reads, what it never reads and where the text
/// stays. Onboarding and Settings both show exactly this, so the consent
/// wording is the same wherever the user meets it (`GOOGLE_PLAY_COMPLIANCE.md`
/// §3.0).
class NotificationAccessCopy extends StatelessWidget {
  const NotificationAccessCopy({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final style = Theme.of(
      context,
    ).textTheme.bodySmall!.copyWith(color: colors.text2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DisclosurePoint(
          Icons.check_circle_outline,
          l10n.notifAccessReadsHead,
          l10n.notifAccessReads(l10n.notifAccessApps),
          colors.accent,
        ),
        DisclosurePoint(
          Icons.block,
          l10n.notifAccessNeverHead,
          l10n.notifAccessIgnores,
          colors.text2,
        ),
        FincyCard(
          radius: Radii.tile,
          padding: FincyCard.inset,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.notifAccessStays, style: style),
              const SizedBox(height: Space.s8),
              Text(l10n.notifAccessGmail, style: style),
            ],
          ),
        ),
      ],
    );
  }
}
