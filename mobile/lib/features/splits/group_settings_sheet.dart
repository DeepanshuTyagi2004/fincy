import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/api/api_exception.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_icon_button.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import 'add_person_sheet.dart';
import 'group_avatar.dart';
import 'files_repository.dart';
import 'people_repository.dart';
import 'person_grid.dart';
import 'photo_picker.dart';
import 'splits_models.dart';
import 'splits_repository.dart';
import 'splits_widgets.dart';

/// How the settings sheet ended for a group that is gone for the user.
enum GroupSettingsResult { left, deleted }

/// Opens the group's settings. When the user leaves or deletes the group it
/// goes to the Splits tab.
Future<void> showGroupSettings(BuildContext context, String groupId) async {
  final result = await Navigator.of(context, rootNavigator: true)
      .push<GroupSettingsResult>(
        MaterialPageRoute(builder: (_) => _SettingsPage(groupId: groupId)),
      );
  if (result != null && context.mounted) context.go(Routes.splits);
}

/// Why a group could not be shown: gone for this user, no network, or other.
Widget groupErrorState(
  BuildContext context,
  Object error, {
  required VoidCallback onRetry,
}) {
  final l10n = AppLocalizations.of(context);
  if (error is ApiException && error.status == 404) {
    return EmptyState(
      icon: Icons.group_off_outlined,
      title: l10n.splitsNotFoundTitle,
      message: l10n.splitsNotFoundMessage,
    );
  }
  return networkErrorStateFor(
    error,
    onRetry: onRetry,
    fallbackTitle: l10n.splitsErrorTitle,
    fallbackMessage: l10n.splitsErrorMessage,
  );
}

class _SettingsPage extends StatelessWidget {
  const _SettingsPage({required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    void leave() => Navigator.of(context).maybePop();
    return FincyScaffold(
      body: Column(
        children: [
          FincyScreenHeader(
            title: l10n.splitsGroupSettings,
            oneLine: true,
            onBack: leave,
            // Leaving saves a changed name, so Save and back do the same.
            action: TextButton(
              key: const ValueKey('group-settings-save'),
              onPressed: leave,
              child: Text(l10n.groupSettingsSave),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                PinnedBody.cardSide,
                Space.s8,
                PinnedBody.cardSide,
                Space.s32,
              ),
              child: GroupSettingsSheet(groupId: groupId),
            ),
          ),
        ],
      ),
    );
  }
}

/// Rename, photo, members, pending invites, leave and delete for one group.
class GroupSettingsSheet extends ConsumerWidget {
  const GroupSettingsSheet({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final detail = ref.watch(groupDetailProvider(groupId));
    final me = ref.watch(meIdProvider);
    if (detail.hasError || me.hasError) {
      return groupErrorState(
        context,
        detail.error ?? me.error!,
        onRetry: () {
          ref
            ..invalidate(groupDetailProvider(groupId))
            ..invalidate(meIdProvider);
        },
      );
    }
    if (!detail.hasValue || !me.hasValue) {
      return LoadingState(message: l10n.splitsLoading);
    }
    return _SettingsBody(group: detail.requireValue, me: me.requireValue);
  }
}

class _SettingsBody extends ConsumerStatefulWidget {
  const _SettingsBody({required this.group, required this.me});

  final GroupDetail group;
  final String me;

  @override
  ConsumerState<_SettingsBody> createState() => _SettingsBodyState();
}

class _SettingsBodyState extends ConsumerState<_SettingsBody> {
  late final TextEditingController _name = TextEditingController(
    text: widget.group.name,
  );
  bool _busy = false;
  String? _error;

  /// The name last sent, so a submit followed by a focus loss saves once.
  String? _sent;

  GroupDetail get _group => widget.group;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// Runs one change. A failure shows the general message, and
  /// [BalanceNotSettled] (the one the server expects) shows [unsettled].
  Future<void> _run(Future<void> Function() change, {String? unsettled}) async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await change();
    } on BalanceNotSettled {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = unsettled ?? l10n.splitsErrorMessage;
      });
      return;
    } on Object {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = l10n.splitsErrorMessage;
      });
      return;
    }
    if (mounted) setState(() => _busy = false);
  }

  void _refresh() => refreshSplits(ref);

  Future<void> _rename(String value) async {
    final name = value.trim();
    if (name.isEmpty) {
      _name.text = _group.name;
      return;
    }
    if (name == _group.name) return;
    _sent = name;
    await _run(() async {
      await ref.read(splitsRepositoryProvider).renameGroup(_group.id, name);
      _refresh();
    });
  }

  /// Saves a changed name when the field loses focus or the sheet closes, not
  /// only on the keyboard's Done. Runs on its own: the sheet may be gone by the
  /// time it answers, so it reads what it needs first and reports only while
  /// the sheet is still there.
  void _saveName() {
    final name = _name.text.trim();
    if (name.isEmpty || name == _group.name || name == _sent) return;
    _sent = name;
    final container = ProviderScope.containerOf(context);
    final failed = AppLocalizations.of(context).splitsErrorMessage;
    unawaited(
      container
          .read(splitsRepositoryProvider)
          .renameGroup(_group.id, name)
          .then(
            (_) => invalidateSplitsData(container.invalidate),
            onError: (_) {
              _sent = null;
              if (mounted) setState(() => _error = failed);
            },
          ),
    );
  }

  /// Picks a photo, uploads it and sets it as the group's picture.
  Future<void> _changePhoto() => _run(() async {
    final pickFailed = AppLocalizations.of(context).splitsPhotoPickFailed;
    final Uint8List? bytes;
    try {
      bytes = await ref.read(photoPickerProvider)(context, square: true);
    } on Object {
      if (mounted) setState(() => _error = pickFailed);
      return;
    }
    if (bytes == null) return;
    final fileId = await ref
        .read(filesRepositoryProvider)
        .upload(bytes, kind: FileKind.groupPhoto);
    await ref.read(splitsRepositoryProvider).setGroupPhoto(_group.id, fileId);
    _refresh();
  });

  Future<void> _removePhoto() => _run(() async {
    await ref.read(splitsRepositoryProvider).setGroupPhoto(_group.id, null);
    _refresh();
  });

  Future<void> _removeMember(Member m) async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmDestructive(
      context,
      title: l10n.splitsRemoveMemberTitle(m.name),
      message: l10n.splitsRemoveMemberMessage(m.name),
      confirmLabel: l10n.splitsRemoveConfirm,
      cancelLabel: l10n.cancel,
    );
    if (!ok || !mounted) return;
    await _run(() async {
      await ref
          .read(splitsRepositoryProvider)
          .removeMember(_group.id, m.userId);
      _refresh();
    }, unsettled: l10n.splitsMemberUnsettled(m.name));
  }

  /// Invites people to the group. The sheet sends the invite itself; the
  /// group is read again so the new pending invite shows.
  Future<void> _addPeople() async {
    await showAddPersonSheet(context, groupId: _group.id);
    if (mounted) _refresh();
  }

  Future<void> _cancelInvite(PendingInvite p) => _run(() async {
    await ref.read(peopleRepositoryProvider).cancel(p.inviteId);
    _refresh();
  });

  Future<void> _leave() async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmDestructive(
      context,
      title: l10n.splitsLeaveTitle(_group.name),
      message: l10n.splitsLeaveMessage,
      confirmLabel: l10n.splitsLeaveConfirm,
      cancelLabel: l10n.cancel,
    );
    if (!ok || !mounted) return;
    await _run(() async {
      await ref
          .read(splitsRepositoryProvider)
          .removeMember(_group.id, widget.me);
      _gone(GroupSettingsResult.left);
    }, unsettled: l10n.splitsLeaveUnsettled);
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmDestructive(
      context,
      title: l10n.splitsDeleteGroupTitle(_group.name),
      message: l10n.splitsDeleteGroupMessage,
      confirmLabel: l10n.splitsDeleteConfirm,
      cancelLabel: l10n.cancel,
    );
    if (!ok || !mounted) return;
    await _run(() async {
      await ref.read(splitsRepositoryProvider).deleteGroup(_group.id);
      _gone(GroupSettingsResult.deleted);
    }, unsettled: l10n.splitsGroupNotSettled);
  }

  /// The group is no longer the user's: the lists are read again and the sheet
  /// closes (the opener then goes to the Splits tab).
  void _gone(GroupSettingsResult result) {
    ref
      ..invalidate(groupsProvider)
      ..invalidate(balancesProvider)
      ..invalidate(balanceSummaryProvider);
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final others = _group.members.where((m) => m.userId != widget.me).toList();
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _saveName();
      },
      child: CardLed(
        card: GroupCover(
          art: GroupArt(groupId: _group.id, photoFileId: _group.photoFileId),
          height: SplitsTokens.settingsCover,
          child: Semantics(
            label: l10n.splitsGroupPhotoLabel,
            container: true,
            explicitChildNodes: true,
            child: Padding(
              padding: const EdgeInsets.all(Space.s12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: SplitsTokens.settingsCover / 2),
                  Wrap(
                    spacing: Space.s8,
                    runSpacing: Space.s8,
                    children: [
                      GroupCoverButton(
                        label: _group.photoFileId == null
                            ? l10n.splitsGroupPhotoAdd
                            : l10n.splitsGroupPhotoChange,
                        icon: Icons.photo_camera_outlined,
                        onPressed: _busy ? null : _changePhoto,
                      ),
                      if (_group.photoFileId != null)
                        GroupCoverButton(
                          label: l10n.splitsRemovePhoto,
                          icon: Icons.delete_outline_rounded,
                          onPressed: _busy ? null : _removePhoto,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        children: [
          const SizedBox(height: Space.s16),
          Focus(
            onFocusChange: (focused) {
              if (!focused) _saveName();
            },
            child: TextField(
              controller: _name,
              enabled: !_busy,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onSubmitted: _rename,
              decoration: InputDecoration(labelText: l10n.splitsGroupName),
            ),
          ),
          const SizedBox(height: Space.s24),
          SectionHeader(
            title: l10n.splitsMembers,
            total: '${_group.members.length}',
          ),
          const SizedBox(height: Space.s12),
          Wrap(
            spacing: Space.s8,
            runSpacing: Space.s8,
            children: [
              for (final m in others)
                _MemberFace(
                  name: m.name,
                  removeLabel: l10n.splitsRemoveMember(m.name),
                  onRemove: _busy ? null : () => _removeMember(m),
                ),
              AddTile(
                icon: Icons.add_rounded,
                label: l10n.splitsAddPeople,
                onTap: _busy ? () {} : _addPeople,
              ),
            ],
          ),
          if (_group.pendingInvites.isNotEmpty) ...[
            const SizedBox(height: Space.s24),
            SectionHeader(title: l10n.splitsPendingInvites),
            const SizedBox(height: Space.s12),
            FincyCard(
              child: Column(
                children: separated([
                  for (final p in _group.pendingInvites)
                    OrbRow(
                      leading: PersonOrb(
                        id: p.userId,
                        name: p.name,
                        size: SplitsTokens.rowOrb,
                      ),
                      title: p.name,
                      trailing: TextButton(
                        onPressed: _busy ? null : () => _cancelInvite(p),
                        child: Text(l10n.splitsCancelInvite),
                      ),
                    ),
                ]),
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: Space.s16),
            Semantics(
              liveRegion: true,
              child: Text(
                _error!,
                style: text.bodyMedium!.copyWith(color: colors.error),
              ),
            ),
          ],
          const SizedBox(height: Space.s24),
          FincyButton(
            label: l10n.splitsLeaveGroup,
            kind: FincyButtonKind.secondary,
            onPressed: _busy ? null : _leave,
          ),
          const SizedBox(height: Space.s12),
          FincyButton(
            label: l10n.splitsDeleteGroup,
            kind: FincyButtonKind.destructive,
            onPressed: _busy ? null : _delete,
          ),
        ],
      ),
    );
  }
}

/// A member's face with a remove button on its corner.
class _MemberFace extends StatelessWidget {
  const _MemberFace({
    required this.name,
    required this.removeLabel,
    required this.onRemove,
  });

  final String name;
  final String removeLabel;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: SplitsTokens.gridTileWidth,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: SplitsTokens.gridTileWidth,
          height: SplitsTokens.gridOrb + Space.s16,
          child: Stack(
            children: [
              Align(
                alignment: Alignment.bottomCenter,
                child: PersonOrb(
                  id: name,
                  name: name,
                  size: SplitsTokens.gridOrb,
                ),
              ),
              Align(
                alignment: AlignmentDirectional.topEnd,
                child: FincyIconButton(
                  icon: Icons.cancel_rounded,
                  label: removeLabel,
                  onPressed: onRemove,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: Space.s4),
        Text(
          name,
          maxLines: SplitsTokens.nameLines,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelLarge,
        ),
      ],
    ),
  );
}
