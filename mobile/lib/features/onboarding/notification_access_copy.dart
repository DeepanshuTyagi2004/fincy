import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';

/// What notification access reads, what it never reads and where the text
/// stays. Onboarding and Settings both show exactly this, so the consent
/// wording is the same wherever the user meets it (`GOOGLE_PLAY_COMPLIANCE.md`
/// §3.0).
class NotificationAccessCopy extends StatelessWidget {
  const NotificationAccessCopy({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DisclosureCopy(
      main: [
        l10n.notifAccessReads(l10n.notifAccessApps),
        l10n.notifAccessIgnores,
      ],
      fine: [l10n.notifAccessStays, l10n.notifAccessGmail],
    );
  }
}

/// A disclosure's words: what is read and not read in full ink, where it goes
/// quieter under it.
class DisclosureCopy extends StatelessWidget {
  const DisclosureCopy({super.key, required this.main, required this.fine});

  final List<String> main;
  final List<String> fine;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final line in main)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.s8),
            child: Text(line, style: FincyType.p.copyWith(color: colors.text)),
          ),
        for (final line in fine)
          Padding(
            padding: const EdgeInsets.only(top: Space.s4),
            child: Text(line, style: FincyType.s.copyWith(color: colors.soft)),
          ),
      ],
    );
  }
}
