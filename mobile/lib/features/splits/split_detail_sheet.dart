import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/format.dart';
import '../../app/providers.dart' show engineProvider;
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import 'people_repository.dart' show peopleProvider;
import 'split_drawer.dart';
import 'split_form.dart';
import 'split_link.dart';
import 'split_photos_row.dart';
import 'splits_models.dart';
import 'splits_repository.dart';

/// Opens one split as a bottom sheet: who paid, each share, who added and
/// edited it, with Edit and Delete (none once it is deleted).
Future<void> showSplitDetail(BuildContext context, String splitId) =>
    showFincyBottomSheet<void>(
      context,
      builder: (_) => SplitDetailSheet(splitId: splitId),
    );

/// A split read from the server; read again after an edit. Every read also
/// keeps the payment behind it in step, so an edit or delete made by someone
/// else (or on another device) reaches the user's share (never throws).
final splitDetailProvider = FutureProvider.autoDispose.family<Expense, String>((
  ref,
  id,
) async {
  final expense = await ref.watch(splitsRepositoryProvider).expense(id);
  unawaited(_relink(ref, expense));
  return expense;
}, retry: (_, _) => null);

Future<void> _relink(Ref ref, Expense expense) async {
  try {
    final me = await ref.read(meIdProvider.future);
    await linkShare(ref.read(engineProvider), saved: expense, meId: me);
  } on Object {
    // Relinked the next time the split is read.
  }
}

class SplitDetailSheet extends ConsumerStatefulWidget {
  const SplitDetailSheet({super.key, required this.splitId});

  final String splitId;

  @override
  ConsumerState<SplitDetailSheet> createState() => _SplitDetailSheetState();
}

class _SplitDetailSheetState extends ConsumerState<SplitDetailSheet> {
  bool _busy = false;
  bool _failed = false;

  Future<void> _edit(Expense e) async {
    final result = await showSplitDrawer(
      context,
      SplitNewArgs(groupId: e.groupId),
      editing: e,
    );
    if (result == SplitResult.saved) {
      ref.invalidate(splitDetailProvider(widget.splitId));
      refreshSplits(ref);
    }
  }

  Future<void> _delete(Expense e) async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmDestructive(
      context,
      title: l10n.splitsDetailDeleteTitle,
      message: l10n.splitsDetailDeleteMessage,
      confirmLabel: l10n.splitsDeleteConfirm,
      cancelLabel: l10n.cancel,
    );
    if (!ok || !mounted) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await deleteSplitLinked(
        ref.read(splitsRepositoryProvider),
        ref.read(engineProvider),
        e.id,
      );
    } on Object {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
      return;
    }
    if (!mounted) return;
    refreshSplits(ref);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final split = ref.watch(splitDetailProvider(widget.splitId));
    final me = ref.watch(meIdProvider).value;
    if (split.hasError) {
      return ErrorState(
        title: l10n.splitsErrorTitle,
        message: l10n.splitsErrorMessage,
        actionLabel: l10n.splitsErrorRetry,
        onAction: () => ref.invalidate(splitDetailProvider(widget.splitId)),
      );
    }
    if (!split.hasValue || me == null) {
      return LoadingState(message: l10n.splitsLoading);
    }
    final e = split.requireValue;
    // Names from the group, else from the people list; unknown is "Someone".
    final names = <String, String>{
      for (final m in ref.watch(peopleProvider).value ?? const <Member>[])
        m.userId: m.name,
      if (e.groupId != null)
        for (final m
            in ref.watch(groupDetailProvider(e.groupId!)).value?.members ??
                const <Member>[])
          m.userId: m.name,
    };
    String nameOf(String id) => id == me
        ? l10n.splitsYou
        : (names[id] ?? '').isEmpty
        ? l10n.splitsSomeone
        : names[id]!;
    return _Detail(
      expense: e,
      nameOf: nameOf,
      busy: _busy,
      failed: _failed,
      onEdit: () => _edit(e),
      onDelete: () => _delete(e),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({
    required this.expense,
    required this.nameOf,
    required this.busy,
    required this.failed,
    required this.onEdit,
    required this.onDelete,
  });

  final Expense expense;
  final String Function(String userId) nameOf;
  final bool busy;
  final bool failed;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final e = expense;
    String day(DateTime d) =>
        formatIstDate(istDayStartUtc(d.year, d.month, d.day));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(e.note ?? l10n.splitsExpenseFallback, style: text.titleLarge),
        const SizedBox(height: Space.s8),
        AmountText(
          Paise(e.paise),
          size: AmountSize.large,
          paise: e.paise % 100 != 0,
        ),
        const SizedBox(height: Space.s4),
        Text(
          '${l10n.splitsDetailPaidBy(nameOf(e.payerUserId))} · ${day(e.occurredOn)}',
          style: text.bodyMedium!.copyWith(color: colors.text2),
        ),
        const SizedBox(height: Space.s24),
        SectionHeader(title: l10n.splitsDetailShares),
        const SizedBox(height: Space.s12),
        FincyCard(
          padding: FincyCard.inset,
          child: Column(
            children: [
              for (final s in e.shares)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: Space.s4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(nameOf(s.userId), style: text.bodyLarge),
                      ),
                      AmountText(Paise(s.paise), paise: s.paise % 100 != 0),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (e.fileIds.isNotEmpty) ...[
          const SizedBox(height: Space.s16),
          SplitPhotoStrip(fileIds: e.fileIds),
        ],
        const SizedBox(height: Space.s16),
        Text(
          l10n.splitsDetailAddedBy(
            nameOf(e.createdBy),
            formatIstDate(e.createdAt),
          ),
          style: text.bodySmall!.copyWith(color: colors.text3),
        ),
        if (e.updatedBy != null)
          Text(
            l10n.splitsDetailEditedBy(nameOf(e.updatedBy!)),
            style: text.bodySmall!.copyWith(color: colors.text3),
          ),
        if (e.deleted)
          Text(
            l10n.splitsDetailDeletedBy(
              e.deletedBy == null ? l10n.splitsSomeone : nameOf(e.deletedBy!),
            ),
            style: text.bodyMedium!.copyWith(color: colors.error),
          )
        else ...[
          if (failed) ...[
            const SizedBox(height: Space.s12),
            Semantics(
              liveRegion: true,
              child: Text(
                l10n.splitsErrorMessage,
                style: text.bodyMedium!.copyWith(color: colors.error),
              ),
            ),
          ],
          const SizedBox(height: Space.s24),
          FincyButton(
            kind: FincyButtonKind.outline,
            label: l10n.splitsDetailEdit,
            onPressed: busy ? null : onEdit,
          ),
          const SizedBox(height: Space.s12),
          FincyButton(
            label: l10n.splitsDetailDelete,
            kind: FincyButtonKind.destructive,
            onPressed: busy ? null : onDelete,
          ),
        ],
      ],
    );
  }
}
