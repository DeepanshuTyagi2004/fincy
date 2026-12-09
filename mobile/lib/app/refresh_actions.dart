import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/shell/fincy_snack.dart';
import '../l10n/gen/app_localizations.dart';
import 'catch_up.dart';

/// Runs a hard refresh (whole SMS inbox, Gmail rescan, notification drain)
/// and tells the user what happened as soon as that is known, not when the
/// reads settle.
Future<void> hardRefreshWithNote(BuildContext context, WidgetRef ref) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final l10n = AppLocalizations.of(context);
  return ref
      .read(catchUpProvider)
      .hardRefresh(
        onDecided: (result) {
          if (!context.mounted || messenger == null) return;
          final message = switch (result) {
            HardRefreshResult.started => l10n.refreshHardStarted,
            HardRefreshResult.tooSoon => l10n.refreshHardTooSoon,
            HardRefreshResult.notAllowed => null,
          };
          if (message != null) showFincySnack(messenger, message);
        },
      );
}
