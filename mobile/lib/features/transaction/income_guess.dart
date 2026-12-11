import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fincy_engine/fincy_engine.dart';

import '../../app/categories.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../shell/fincy_snack.dart';
import 'entry_display.dart';

/// Confirms Fincy's guess for an unsorted received payment (#173): the same
/// write as choosing it in the category sheet for this payment only, and the
/// same snack. [guess] is the entry's `incomeGuess`.
Future<void> confirmIncomeGuess(
  BuildContext context,
  WidgetRef ref,
  LedgerEntry entry,
  String guess,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  try {
    await ref.read(engineProvider).setCategory(entry.id, guess);
  } on Object {
    showFincySnack(messenger, l10n.txnCategoryFailed);
    return;
  }
  showFincySnack(
    messenger,
    l10n.txnCategoryChangedOne(categoryLabel(l10n, guess)),
  );
}

/// The small check on a list row that confirms the guessed category. Its tap
/// area is 48 dp; it never opens the row.
class GuessConfirmButton extends ConsumerWidget {
  const GuessConfirmButton({super.key, required this.entry});

  final LedgerEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final guess = entry.incomeGuess!;
    final label = l10n.txnConfirmCategory(categoryLabel(l10n, guess));
    // One action for a finger and for a screen reader.
    void confirm() => confirmIncomeGuess(context, ref, entry, guess);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: confirm,
      child: GestureDetector(
        key: const ValueKey('row-confirm-guess'),
        behavior: HitTestBehavior.opaque,
        onTap: confirm,
        child: SizedBox.square(
          dimension: Space.minTarget,
          child: Icon(
            Icons.check_rounded,
            size: Sizes.pillIcon,
            color: colors.text2,
          ),
        ),
      ),
    );
  }
}
