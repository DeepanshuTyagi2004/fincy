import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/clock.dart';
import '../../app/format.dart';
import '../../app/theme/fincy_colors.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/swipe_action.dart';
import '../sorting/question_when.dart';
import '../splits/split_detail_sheet.dart' show showSplitDetail;
import '../splits/split_drawer.dart';
import '../splits/split_form.dart' show SplitNewArgs;
import 'entry_display.dart';

/// Whether a payment can be split by swiping it (#176): a debit that counts,
/// is not a transfer, is not in a linked group and is not split yet (a split
/// payment opens its split on tap instead).
bool canSwipeToSplit(LedgerEntry entry) =>
    entry.direction == Direction.debit &&
    !entry.excluded &&
    entry.ledgerClass != LedgerClass.transfer &&
    entry.groupStatus == null &&
    entry.splitId == null &&
    entry.settlementId == null;

/// The screen reader action that splits [entry]: one stop with the row's own
/// label. Null when the payment cannot be split by swiping.
Map<CustomSemanticsAction, VoidCallback>? splitSemanticsActions(
  BuildContext context,
  LedgerEntry entry,
) => canSwipeToSplit(entry)
    ? {
        CustomSemanticsAction(
          label: AppLocalizations.of(context).swipeSplitLabel,
        ): () =>
            startSplit(context, entry),
      }
    : null;

/// Opens the split drawer for a payment that is not split yet, with its bank
/// amount, payee and day. A payment that already has a split opens that split
/// instead: it is never split twice.
void startSplit(BuildContext context, LedgerEntry entry) {
  final splitId = entry.splitId;
  if (splitId != null) {
    showSplitDetail(context, splitId);
    return;
  }
  showSplitDrawer(context, splitArgsFor(context, entry));
}

/// The drawer's start for [entry]: its bank amount, payee, day and the same
/// meta line the Today card shows, so the header names the payment.
SplitNewArgs splitArgsFor(BuildContext context, LedgerEntry entry) {
  final l10n = AppLocalizations.of(context);
  final payee = entry.payeeLabelText(l10n);
  final when = questionWhen(
    l10n,
    entry.occurredAt,
    ProviderScope.containerOf(context).read(clockSourceProvider)(),
  );
  return SplitNewArgs(
    paise: entry.paidAmount.value,
    note: payee,
    txnId: entry.id,
    occurredOn: istDay(entry.occurredAt),
    payee: payee,
    sourceLine: l10n.justPaidSubLine(entry.bank, entry.methodLabel(l10n), when),
  );
}

/// Swipe a row left to reveal a "Split" panel (see [SwipeAction]).
class SwipeToSplit extends StatelessWidget {
  const SwipeToSplit({
    super.key,
    required this.child,
    required this.enabled,
    required this.onSplit,
    this.verticalInset = 0,
  });

  final Widget child;
  final bool enabled;
  final VoidCallback onSplit;
  final double verticalInset;

  /// Share of the width that commits the swipe.
  static const double commitFraction = SwipeAction.commitFraction;

  /// A leftward fling faster than this commits at any distance (px/s).
  static const double flingVelocity = SwipeAction.flingVelocity;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return SwipeAction(
      enabled: enabled,
      onTrigger: onSplit,
      icon: Icons.call_split_rounded,
      label: AppLocalizations.of(context).swipeSplitLabel,
      color: colors.accent,
      verticalInset: verticalInset,
      child: child,
    );
  }
}
