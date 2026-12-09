import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/gen/app_localizations.dart';
import '../widgets/refresh_pill.dart';
import 'catch_up.dart';

/// Runs a hard refresh (whole SMS inbox, Gmail rescan, notification drain)
/// and shows the pill (#126) as soon as the answer is known, not when the
/// reads settle: "re-reading" until the reads end, or "up to date" for a
/// moment when it was too soon.
Future<void> hardRefreshWithNote(BuildContext context, WidgetRef ref) {
  final l10n = AppLocalizations.of(context);
  RefreshPillHandle? pill;
  return ref
      .read(catchUpProvider)
      .hardRefresh(
        onDecided: (result) {
          if (!context.mounted) return;
          pill = switch (result) {
            HardRefreshResult.started => showRefreshPill(
              context,
              text: l10n.refreshHardStarted,
              working: true,
            ),
            HardRefreshResult.tooSoon => showRefreshPill(
              context,
              text: l10n.refreshHardTooSoon,
              working: false,
            ),
            HardRefreshResult.notAllowed => null,
          };
        },
      )
      .whenComplete(() => pill?.settle());
}
