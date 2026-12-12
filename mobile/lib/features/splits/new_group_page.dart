import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import 'files_repository.dart';
import 'group_avatar.dart';
import 'add_person_sheet.dart';
import 'pending_people.dart';
import 'people_repository.dart';
import 'photo_picker.dart';
import 'splits_models.dart';
import 'splits_repository.dart';
import 'splits_widgets.dart';

/// New group, a full screen: a name and the people to start with. Fincy users
/// are picked from the people the user already splits with and go to
/// `POST /v1/groups`; a person not on Fincy yet is added here and stays on
/// this device. A group of only the user is fine: others join later. Once it
/// is made its own page opens.
class NewGroupPage extends ConsumerStatefulWidget {
  const NewGroupPage({super.key});

  @override
  ConsumerState<NewGroupPage> createState() => _NewGroupPageState();
}

class _NewGroupPageState extends ConsumerState<NewGroupPage> {
  final _group = TextEditingController();
  final _picked = <String>{};

  /// People on Fincy added with the sheet who are not connected yet: once the
  /// group exists each gets an invite and joins when they accept.
  final _invitees = <Member>[];

  /// The group once the server made it: a retry after a later failure goes on
  /// from here instead of creating a second group.
  String? _createdId;
  bool _busy = false;
  String? _error;

  /// The group's picture, uploaded as soon as it is picked.
  String? _photoId;
  bool _photoUploading = false;

  @override
  void dispose() {
    _group.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _error = null);
    try {
      final bytes = await ref.read(photoPickerProvider)(context, square: true);
      if (bytes == null || !mounted) return;
      setState(() => _photoUploading = true);
      final id = await ref
          .read(filesRepositoryProvider)
          .upload(bytes, kind: FileKind.groupPhoto);
      if (mounted) setState(() => _photoId = id);
    } on Object {
      if (mounted) setState(() => _error = l10n.splitsPhotoPickFailed);
    } finally {
      if (mounted) setState(() => _photoUploading = false);
    }
  }

  void _toggle(String id) => setState(() {
    if (!_picked.add(id)) _picked.remove(id);
  });

  Future<void> _addPerson() async {
    final picked = await showAddPersonSheet(context, deferInvite: true);
    if (!mounted || picked == null) return;
    setState(() {
      _error = null;
      switch (picked) {
        case LocalPerson(:final member):
          _picked.add(member.id);
        case FincyPerson(:final member):
          if (!_invitees.any((m) => m.userId == member.userId)) {
            _invitees.add(member);
          }
      }
    });
  }

  Future<void> _create() async {
    final l10n = AppLocalizations.of(context);
    final name = _group.text.trim();
    if (name.isEmpty) {
      setState(() => _error = l10n.splitsGroupNameInvalid);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      _createdId ??= (await ref.read(splitsRepositoryProvider).createGroup(
        name,
        [
          for (final id in _picked)
            if (!id.startsWith(pendingIdPrefix)) id,
        ],
        photoFileId: _photoId,
      )).id;
      await ref.read(pendingPeopleProvider.notifier).addToGroup(_createdId!, [
        for (final id in _picked)
          if (id.startsWith(pendingIdPrefix)) id,
      ]);
      // Fincy people who are not connected yet are invited, one by one: a
      // person who declined recently or is in already is simply skipped.
      final people = ref.read(peopleRepositoryProvider);
      for (final m in [..._invitees]) {
        try {
          await people.inviteToGroup(_createdId!, m.userId);
        } on ReinviteTooSoon {
          // Skipped, see above.
        } on AlreadyMember {
          // Skipped, see above.
        }
        _invitees.remove(m);
      }
      ref.invalidate(invitesProvider);
      refreshSplits(ref);
      if (!mounted) return;
      // The new group's page replaces this one, so back goes to Splits.
      context.pushReplacement(Routes.groupOf(_createdId!));
    } on Object {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = l10n.splitsGroupFailed;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final people = ref.watch(peopleProvider);
    final pending = ref.watch(pendingPeopleProvider).value;

    final Widget body;
    if (people.hasError) {
      body = ErrorState(
        title: l10n.splitsErrorTitle,
        message: l10n.splitsErrorMessage,
        actionLabel: l10n.splitsErrorRetry,
        onAction: () => ref.invalidate(peopleProvider),
      );
    } else if (!people.hasValue) {
      body = LoadingState(message: l10n.splitsLoading);
    } else {
      Widget chip(String id, String name, String? hue) => FilterChip(
        avatar: PersonOrb(id: id, hue: hue, size: SplitsTokens.chipOrb),
        label: Text(name),
        selected: _picked.contains(id),
        onSelected: (_) => _toggle(id),
      );
      body = PinnedBody(
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FincyCard(
              padding: FincyCard.inset,
              child: TextField(
                controller: _group,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(labelText: l10n.splitsGroupName),
              ),
            ),
            const SizedBox(height: Space.s16),
            Row(
              children: [
                Semantics(
                  label: l10n.splitsGroupPhotoLabel,
                  child: _photoUploading
                      ? const SizedBox.square(
                          dimension: SplitsTokens.personOrb,
                          child: Center(child: CircularProgressIndicator()),
                        )
                      : _photoId == null
                      // A new group has no id yet, so no orb: its orb would
                      // differ from the one the created group gets.
                      ? FincyCard(
                          radius: Radii.pill,
                          child: SizedBox.square(
                            dimension: SplitsTokens.personOrb,
                            child: Icon(
                              Icons.photo_camera_outlined,
                              color: colors.text2,
                            ),
                          ),
                        )
                      : GroupAvatar(
                          groupId: _photoId!,
                          photoFileId: _photoId,
                          size: SplitsTokens.personOrb,
                        ),
                ),
                const SizedBox(width: Space.s16),
                Expanded(
                  child: FincyButton(
                    label: _photoId == null
                        ? l10n.splitsGroupPhotoAdd
                        : l10n.splitsGroupPhotoChange,
                    kind: FincyButtonKind.secondary,
                    onPressed: _busy || _photoUploading ? null : _pickPhoto,
                  ),
                ),
              ],
            ),
            const SizedBox(height: Space.s24),
            SectionHeader(title: l10n.splitsGroupMembers),
            const SizedBox(height: Space.s12),
            Wrap(
              spacing: Space.s8,
              runSpacing: Space.s8,
              children: [
                for (final m in people.requireValue)
                  chip(m.userId, m.name, m.orbHue),
                for (final m in pending?.members ?? const <PendingMember>[])
                  chip(m.id, m.name, null),
                for (final m in _invitees)
                  FilterChip(
                    avatar: PersonOrb(
                      id: m.userId,
                      hue: m.orbHue,
                      size: SplitsTokens.chipOrb,
                    ),
                    label: Text(m.name),
                    selected: true,
                    onSelected: (_) => setState(() => _invitees.remove(m)),
                  ),
                ActionChip(
                  avatar: const Icon(Icons.person_add_alt_1_rounded),
                  label: Text(l10n.splitsAddPerson),
                  onPressed: _addPerson,
                ),
              ],
            ),
          ],
        ),
        actions: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_error != null) ...[
              Semantics(
                liveRegion: true,
                child: Text(
                  _error!,
                  style: text.bodyMedium!.copyWith(color: colors.error),
                ),
              ),
              const SizedBox(height: Space.s12),
            ],
            FincyButton(
              kind: FincyButtonKind.outline,
              label: l10n.splitsGroupCreate,
              onPressed: _busy || _photoUploading ? null : _create,
            ),
          ],
        ),
      );
    }

    return FincyScaffold(
      body: Column(
        children: [
          SplitsHeader(title: l10n.splitsNewGroup),
          Expanded(child: body),
        ],
      ),
    );
  }
}
