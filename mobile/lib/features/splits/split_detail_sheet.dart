import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/format.dart';
import '../../app/providers.dart' show engineProvider;
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../app/user_name.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/states.dart';
import '../shell/fincy_snack.dart';
import 'people_repository.dart' show peopleProvider;
import 'share_text.dart';
import 'split_drawer.dart';
import '../../widgets/fincy_icon_button.dart';
import '../../widgets/list_row.dart';
import '../../widgets/section_header.dart';
import 'split_form.dart';
import 'split_link.dart';
import 'split_photos_row.dart';
import 'split_receipt.dart';
import 'splits_models.dart';
import 'splits_repository.dart';
import 'splits_widgets.dart';

/// Opens one split as a bottom sheet: who paid, each share, who added and
/// edited it, with Edit and Delete (none once it is deleted).
Future<void> showSplitDetail(BuildContext context, String splitId) =>
    showFincyBottomSheet<void>(
      context,
      builder: (_) => SplitDetailSheet(splitId: splitId),
    );

/// Hands the split to the share sheet as text. It is read by someone else: the
/// user goes by their own name, or "me" when none is saved.
Future<void> shareSplit(
  BuildContext context,
  WidgetRef ref,
  Expense e, {
  required String me,
  required String Function(String) nameOf,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context);
  final mine = ref.read(userNameProvider);
  String sent(String id) => id != me
      ? nameOf(id)
      : mine.isEmpty
      ? l10n.splitsShareMe
      : mine;
  final payer = e.payerUserId == me && mine.isEmpty
      ? l10n.splitsShareMePayer
      : sent(e.payerUserId);
  try {
    await ref.read(inviteSharerProvider)(
      splitSummary(l10n, e, sent, payer: payer),
    );
  } on Object {
    showFincySnack(messenger, l10n.inviteOpenFailed);
  }
}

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

  /// Why the delete did not happen; null while there is nothing to say.
  String? _error;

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
      goes: l10n.splitDeleteGoes,
      stays: l10n.splitDeleteStays,
      confirmLabel: l10n.splitsDeleteConfirm,
      cancelLabel: l10n.cancel,
    );
    if (!ok || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await deleteSplitLinked(
        ref.read(splitsRepositoryProvider),
        ref.read(engineProvider),
        e.id,
      );
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = outOfGroupMessage(l10n, e) ?? l10n.splitsErrorMessage;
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
    // Watched so the name is ready when Share is tapped.
    ref.watch(userNameProvider);
    if (split.hasError) {
      return Morph(
        child: ErrorState(
          title: l10n.splitsErrorTitle,
          message: l10n.splitsErrorMessage,
          actionLabel: l10n.splitsErrorRetry,
          onAction: () => ref.invalidate(splitDetailProvider(widget.splitId)),
        ),
      );
    }
    if (!split.hasValue || me == null) {
      return Morph(child: LoadingState(message: l10n.splitsLoading));
    }
    final e = split.requireValue;
    // Names from the group, else from the people list; unknown is "Someone".
    final names = <String, String>{
      for (final m in ref.watch(peopleProvider).value ?? const <Member>[])
        m.userId: m.name,
      if (e.groupId != null)
        if (ref.watch(groupDetailProvider(e.groupId!)).value case final group?)
          for (final m in [...group.members, ...group.formerMembers])
            m.userId: m.name,
    };
    String nameOf(String id) => id == me
        ? l10n.splitsYou
        : (names[id] ?? '').isEmpty
        ? l10n.splitsSomeone
        : names[id]!;
    // Mid-sentence the user is "you", not "You".
    String inline(String id) => id == me ? l10n.splitPayerYou : nameOf(id);
    final group = e.groupId == null
        ? null
        : ref
              .watch(groupsProvider)
              .value
              ?.where((g) => g.id == e.groupId)
              .firstOrNull
              ?.name;
    return Morph(
      child: _Detail(
        expense: e,
        group: group,
        me: me,
        nameOf: nameOf,
        inline: inline,
        busy: _busy,
        error: _error,
        onEdit: () => _edit(e),
        onShare: () => shareSplit(context, ref, e, me: me, nameOf: nameOf),
        onDelete: () => _delete(e),
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({
    required this.expense,
    required this.group,
    required this.me,
    required this.nameOf,
    required this.inline,
    required this.busy,
    required this.error,
    required this.onEdit,
    required this.onShare,
    required this.onDelete,
  });

  final Expense expense;
  final String? group;
  final String me;
  final String Function(String userId) nameOf;

  /// [nameOf] for a name inside a sentence.
  final String Function(String userId) inline;
  final bool busy;
  final String? error;
  final VoidCallback onEdit;
  final VoidCallback onShare;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final e = expense;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!e.deleted)
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              FincyIconButton(
                key: const ValueKey('detail-edit'),
                icon: Icons.edit_outlined,
                label: l10n.splitsDetailEdit,
                onPressed: busy ? null : onEdit,
              ),
              FincyIconButton(
                key: const ValueKey('detail-share'),
                icon: Icons.ios_share,
                label: l10n.splitsDetailShare,
                onPressed: busy ? null : onShare,
              ),
            ],
          ),
        SplitHead(expense: e, group: group, payer: inline(e.payerUserId)),
        const SizedBox(height: Space.s16),
        SectionHeader(title: l10n.splitsShares),
        SplitShares(expense: e, me: me, nameOf: nameOf, inline: inline),
        if (e.fileIds.isNotEmpty) ...[
          const SizedBox(height: Space.s16),
          Text(
            l10n.splitsDetailPhotos(e.fileIds.length),
            style: text.bodySmall!.copyWith(color: colors.soft),
          ),
          const SizedBox(height: Space.s8),
          SplitPhotoStrip(fileIds: e.fileIds),
        ],
        const SizedBox(height: Space.s16),
        SectionHeader(title: l10n.splitsHistory),
        ListRow(
          title: l10n.splitsDetailAddedBy(
            inline(e.createdBy),
            formatIstDate(e.createdAt),
          ),
          titleMaxLines: 3,
          subtitle: formatIstTime(e.createdAt),
        ),
        if (e.updatedBy != null)
          ListRow(
            title: l10n.splitsDetailEditedBy(inline(e.updatedBy!)),
            titleMaxLines: 3,
            subtitle: e.updatedAt == null
                ? null
                : '${formatIstDate(e.updatedAt!)} · '
                      '${formatIstTime(e.updatedAt!)}',
          ),
        if (e.deleted)
          Text(
            l10n.splitsDetailDeletedBy(
              e.deletedBy == null ? l10n.splitsSomeone : inline(e.deletedBy!),
            ),
            style: text.bodyMedium!.copyWith(color: colors.danger),
          )
        else ...[
          Reveal(
            child: error == null
                ? null
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: Space.s12),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          error!,
                          style: text.bodyMedium!.copyWith(
                            color: colors.danger,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: Space.s24),
          FincyButton(
            key: const ValueKey('detail-delete'),
            kind: FincyButtonKind.destructive,
            icon: Icons.delete_outline_rounded,
            label: l10n.splitsDetailDelete,
            onPressed: busy ? null : onDelete,
          ),
        ],
      ],
    );
  }
}
