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
import '../../widgets/list_search.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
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
  final name = GroupNameSave();
  final result = await Navigator.of(context, rootNavigator: true)
      .push<GroupSettingsResult>(
        MaterialPageRoute(
          builder: (_) => _SettingsPage(groupId: groupId, name: name),
        ),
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

/// How the page's Save reaches the name field below it.
class GroupNameSave {
  /// Saves the name, then leaves the page; only once, however often asked.
  Future<void> Function()? leave;

  /// True while a leave waits for the name to be saved.
  final sending = ValueNotifier(false);
}

class _SettingsPage extends StatelessWidget {
  const _SettingsPage({required this.groupId, required this.name});

  final String groupId;
  final GroupNameSave name;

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
            // Save leaves only once the name is saved. Back saves too, and
            // says so when that fails; back again drops the change.
            action: ValueListenableBuilder(
              valueListenable: name.sending,
              builder: (context, sending, _) => TextButton(
                key: const ValueKey('group-settings-save'),
                onPressed: sending
                    ? null
                    : () => name.leave == null
                          ? Navigator.of(context).pop()
                          : name.leave!(),
                child: sending
                    ? const SizedBox.square(
                        dimension: Space.s16,
                        child: CircularProgressIndicator(),
                      )
                    : Text(l10n.groupSettingsSave),
              ),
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
              child: GroupSettingsSheet(groupId: groupId, name: name),
            ),
          ),
        ],
      ),
    );
  }
}

/// Rename, photo, members, pending invites, leave and delete for one group.
class GroupSettingsSheet extends ConsumerWidget {
  const GroupSettingsSheet({super.key, required this.groupId, this.name});

  final String groupId;
  final GroupNameSave? name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final detail = ref.watch(groupDetailProvider(groupId));
    final me = ref.watch(meIdProvider);
    final Widget body;
    if (detail.hasError || me.hasError) {
      body = groupErrorState(
        context,
        detail.error ?? me.error!,
        onRetry: () {
          ref
            ..invalidate(groupDetailProvider(groupId))
            ..invalidate(meIdProvider);
        },
      );
    } else if (!detail.hasValue || !me.hasValue) {
      body = LoadingState(message: l10n.splitsLoading);
    } else {
      body = _SettingsBody(
        group: detail.requireValue,
        me: me.requireValue,
        name: name,
      );
    }
    return Morph(
      child: KeyedSubtree(key: ValueKey(body.runtimeType), child: body),
    );
  }
}

class _SettingsBody extends ConsumerStatefulWidget {
  const _SettingsBody({required this.group, required this.me, this.name});

  final GroupNameSave? name;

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

  /// The name being sent, so a submit followed by a focus loss saves once.
  (String, Future<bool>)? _sending;

  /// The last name the server took, and the last it refused.
  String? _saved;
  String? _refused;

  /// The page was left: losing the focus on the way out sends nothing.
  bool _left = false;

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

  bool _leaving = false;

  /// Back and Save: waits for the name, then leaves once. Stays when the name
  /// cannot be saved.
  Future<void> _leavePage() async {
    if (_leaving) return;
    _leaving = true;
    final sending = widget.name?.sending;
    final navigator = Navigator.of(context);
    sending?.value = true;
    final saved = await _saveName();
    if (!mounted) return;
    if (saved) {
      navigator.pop();
    } else {
      _leaving = false;
      sending?.value = false;
    }
  }

  /// Sends a changed name; true once nothing is left to save. An empty name
  /// is put back.
  Future<bool> _saveName() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      _name.text = _group.name;
      return Future.value(true);
    }
    if (name == (_saved ?? _group.name)) return Future.value(true);
    if (_sending case (final sent, final answer) when sent == name) {
      return answer;
    }
    final answer = _rename(name);
    _sending = (name, answer);
    return answer;
  }

  /// Read before sending: the page may be gone by the time it answers.
  Future<bool> _rename(String name) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final repo = ref.read(splitsRepositoryProvider);
    final failed = AppLocalizations.of(context).splitsErrorMessage;
    try {
      await repo.renameGroup(_group.id, name);
    } on Object {
      _sending = null;
      if (mounted) {
        setState(() {
          _refused = name;
          _error = failed;
        });
      }
      return false;
    }
    _sending = null;
    invalidateSplitsData(container.invalidate);
    if (mounted) {
      setState(() {
        _saved = name;
        _refused = null;
        _error = null;
      });
    }
    return true;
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
      goes: l10n.memberRemoveGoes(m.name),
      stays: l10n.memberRemoveStays,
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
    try {
      await ref.read(peopleRepositoryProvider).cancel(p.inviteId);
    } on ApiException catch (e) {
      // Answered since the sheet was drawn: the fresh group says how.
      if (e.status != 404) rethrow;
    }
    _refresh();
  });

  Future<void> _leave() async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmDestructive(
      context,
      title: l10n.splitsLeaveTitle(_group.name),
      goes: l10n.groupLeaveGoes,
      stays: l10n.groupLeaveStays,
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
      goes: l10n.groupDeleteGoes,
      stays: l10n.groupDeleteStays,
      note: l10n.groupDeleteNote,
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
    widget.name?.leave = _leavePage;
    final people = <({String name, Member? member, PendingInvite? invite})>[
      for (final m in others) (name: m.name, member: m, invite: null),
      for (final p in _group.pendingInvites)
        (name: p.name, member: null, invite: p),
    ];
    return ValueListenableBuilder(
      valueListenable: _name,
      // A changed name holds a back until it is saved; one already refused
      // does not, and is dropped.
      builder: (context, value, child) {
        final typed = value.text.trim();
        return PopScope(
          canPop:
              typed.isEmpty ||
              typed == (_saved ?? _group.name) ||
              typed == _refused,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) {
              _left = true;
              if (typed != _refused) unawaited(_saveName());
              return;
            }
            unawaited(_leavePage());
          },
          child: child!,
        );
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
              if (!focused && !_left) _saveName();
            },
            child: TextField(
              controller: _name,
              enabled: !_busy,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              maxLength: groupNameMaxLength,
              onSubmitted: (_) => _saveName(),
              decoration: InputDecoration(
                labelText: l10n.splitsGroupName,
                counterText: '',
              ),
            ),
          ),
          const SizedBox(height: Space.s24),
          SectionHeader(
            title: l10n.splitsMembers,
            total: '${_group.members.length}',
          ),
          const SizedBox(height: Space.s12),
          // One search over members and the invites still open.
          MorphSize(
            child:
                ListSearch<
                  ({String name, Member? member, PendingInvite? invite})
                >(
                  key: const ValueKey('group-people-search'),
                  items: people,
                  text: (p) => p.name,
                  builder: (context, shown) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: Space.s8,
                        runSpacing: Space.s8,
                        children: [
                          for (final p in shown)
                            if (p.member case final m?)
                              _MemberFace(
                                name: m.name,
                                removeLabel: l10n.splitsRemoveMember(m.name),
                                onRemove: _busy ? null : () => _removeMember(m),
                              ),
                          // Level with the faces, which leave room for their ×.
                          Padding(
                            padding: const EdgeInsets.only(
                              top:
                                  Space.s16 -
                                  Space.s4 -
                                  SplitsTokens.gridRingGap,
                            ),
                            child: PersonGridTile(
                              key: const ValueKey('group-add-people'),
                              id: 'add',
                              name: l10n.addPersonAdd,
                              semanticsLabel: l10n.splitsAddPeople,
                              icon: Icons.add_rounded,
                              dashed: true,
                              onTap: _busy ? () {} : _addPeople,
                            ),
                          ),
                        ],
                      ),
                      Reveal(
                        child: !shown.any((p) => p.invite != null)
                            ? null
                            : Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const SizedBox(height: Space.s24),
                                  SectionHeader(
                                    title: l10n.splitsPendingInvites,
                                  ),
                                  const SizedBox(height: Space.s12),
                                  FincyCard(
                                    child: Column(
                                      children: separated([
                                        for (final p in shown)
                                          if (p.invite case final invite?)
                                            OrbRow(
                                              leading: PersonOrb(
                                                id: invite.userId,
                                                name: invite.name,
                                                size: SplitsTokens.rowOrb,
                                              ),
                                              title: invite.name,
                                              trailing: TextButton(
                                                onPressed: _busy
                                                    ? null
                                                    : () =>
                                                          _cancelInvite(invite),
                                                child: Text(
                                                  l10n.splitsCancelInvite,
                                                ),
                                              ),
                                            ),
                                      ]),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ],
                  ),
                ),
          ),
          Reveal(
            child: _error == null
                ? null
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: Space.s16),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _error!,
                          style: text.bodyMedium!.copyWith(color: colors.error),
                        ),
                      ),
                    ],
                  ),
          ),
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
