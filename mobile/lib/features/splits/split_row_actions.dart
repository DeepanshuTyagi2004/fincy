import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/list_row.dart';
import '../../widgets/swipe_action.dart';
import '../shell/fincy_snack.dart';
import 'pending_people.dart';
import 'split_drawer.dart';
import 'split_form.dart' show SplitNewArgs, SplitResult;
import 'split_link.dart';
import 'splits_models.dart';
import 'splits_repository.dart';
import 'splits_widgets.dart';

/// Edits a saved split in the drawer; true when it was saved.
Future<bool> editSplitRow(
  BuildContext context,
  WidgetRef ref,
  Expense e,
) async {
  final result = await showSplitDrawer(
    context,
    SplitNewArgs(groupId: e.groupId),
    editing: e,
  );
  if (result != SplitResult.saved) return false;
  refreshSplits(ref);
  return true;
}

/// Deletes a saved split (and clears its payment's share), then reads the
/// lists again. On any failure (404, 403, offline) it says so and reads them
/// again too, so a split that is already gone leaves the list. True when it
/// was deleted.
Future<bool> deleteSplitRow(
  BuildContext context,
  WidgetRef ref,
  Expense e,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context);
  try {
    await deleteSplitLinked(
      ref.read(splitsRepositoryProvider),
      ref.read(engineProvider),
      e.id,
    );
  } on Object catch (e) {
    refreshSplits(ref);
    showFincySnack(
      messenger,
      outOfGroupMessage(l10n, e) ?? l10n.splitDeleteFailed,
    );
    return false;
  }
  refreshSplits(ref);
  return true;
}

/// Takes a device-only entry (an amount kept for someone not on Fincy yet) off
/// this device.
Future<void> deleteLocalEntry(WidgetRef ref, PendingEntry entry) =>
    ref.read(pendingPeopleProvider.notifier).removeEntry(entry);

/// A split row that can be deleted (and edited): swipe left for a red Delete
/// panel, or long-press for Edit and Delete. Delete always asks first, naming
/// the split. [onEdit] is null for a device-only entry; [onDelete] runs after
/// the user confirms.
class SplitRowActions extends StatelessWidget {
  const SplitRowActions({
    super.key,
    required this.title,
    required this.paise,
    required this.builder,
    required this.onDelete,
    this.onEdit,
    this.local = false,
  });

  final String title;
  final int paise;

  /// Builds the row, handing it the screen reader actions.
  final Widget Function(Map<CustomSemanticsAction, VoidCallback> actions)
  builder;
  final Future<void> Function() onDelete;
  final VoidCallback? onEdit;

  /// A device-only entry: the confirmation says it leaves this phone only.
  final bool local;

  Future<void> _confirmDelete(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmDestructive(
      context,
      title: l10n.splitDeleteRowTitle(
        title,
        formatRupees(Paise(paise.abs()), paise: paise.abs() % 100 != 0),
      ),
      message: local
          ? l10n.splitDeleteLocalMessage
          : l10n.splitsDetailDeleteMessage,
      confirmLabel: l10n.splitsDeleteConfirm,
      cancelLabel: l10n.cancel,
    );
    if (ok && context.mounted) await onDelete();
  }

  Future<void> _menu(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final edit = onEdit;
    return showFincyBottomSheet<void>(
      context,
      title: l10n.splitRowMenuTitle(
        title,
        formatRupees(Paise(paise.abs()), paise: paise.abs() % 100 != 0),
      ),
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (edit != null)
            ListRow(
              key: const ValueKey('split-row-edit'),
              icon: Icons.edit_outlined,
              title: l10n.splitsDetailEdit,
              onTap: () {
                Navigator.of(sheet).pop();
                edit();
              },
            ),
          ListRow(
            key: const ValueKey('split-row-delete'),
            icon: Icons.delete_outline_rounded,
            iconColor: context.fincyColors.error,
            title: l10n.splitsDetailDelete,
            onTap: () {
              Navigator.of(sheet).pop();
              _confirmDelete(context);
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final edit = onEdit;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onLongPress: () => _menu(context),
      child: SwipeAction(
        enabled: true,
        onTrigger: () => _confirmDelete(context),
        icon: Icons.delete_outline_rounded,
        label: l10n.splitsDetailDelete,
        color: colors.error,
        verticalInset: Space.s4,
        child: builder({
          CustomSemanticsAction(label: l10n.splitsDetailDelete): () =>
              _confirmDelete(context),
          if (edit != null)
            CustomSemanticsAction(label: l10n.splitsDetailEdit): edit.call,
        }),
      ),
    );
  }
}
