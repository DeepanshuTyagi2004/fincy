import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../app/dealt.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/search_field.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import 'files_repository.dart';
import 'group_avatar.dart';
import 'add_person_sheet.dart';
import 'pending_people.dart';
import 'people_repository.dart';
import 'photo_picker.dart';
import 'person_grid.dart';
import 'split_snapshot.dart';
import 'split_usage.dart';
import 'splits_models.dart';
import 'splits_repository.dart';
import 'splits_widgets.dart';

/// The cover's least height.
const double _coverHeight = 220;

/// New group, a full screen: the group's cover (its photo or colour), a name and the people to start with
/// (searchable, used most first). Fincy users are picked from the people the
/// user already splits with and go to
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
  final _search = TextEditingController();
  final _picked = <String>{};

  /// People on Fincy added with the sheet who are not connected yet: once the
  /// group exists each gets an invite and joins when they accept.
  final _invitees = <Member>[];

  /// The group once the server made it: a retry after a later failure goes on
  /// from here instead of creating a second group.
  String? _createdId;

  /// The group as the server has it. After a lost reply that is the first
  /// try's, whatever the form says now.
  Group? _made;
  bool _tried = false;
  bool _busy = false;
  String? _error;

  /// Sent with every try of this form: a retry never makes a second group.
  final _clientId = const Uuid().v4();

  /// The group's picture, uploaded as soon as it is picked.
  String? _photoId;
  bool _photoUploading = false;

  /// The colour the group will get: shown here and kept when it is made.
  Dealt? _colour;

  @override
  void dispose() {
    _group.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _error = null);
    var picked = false;
    try {
      final bytes = await ref.read(photoPickerProvider)(context, square: true);
      if (bytes == null || !mounted) return;
      picked = true;
      setState(() => _photoUploading = true);
      final id = await ref
          .read(filesRepositoryProvider)
          .upload(bytes, kind: FileKind.groupPhoto);
      if (mounted) setState(() => _photoId = id);
    } on Object {
      if (mounted) {
        setState(
          () => _error = picked
              ? l10n.splitsPhotoUploadFailed
              : l10n.splitsPhotoPickFailed,
        );
      }
    } finally {
      if (mounted) setState(() => _photoUploading = false);
    }
  }

  void _toggle(String id) => setState(() {
    if (!_picked.add(id)) _picked.remove(id);
  });

  Future<void> _addPerson(AddPersonStart start) async {
    final picked = await showAddPersonSheet(
      context,
      deferInvite: true,
      start: start,
    );
    if (!mounted || picked == null) return;
    setState(() {
      _error = null;
      switch (picked) {
        case LocalPerson(:final member):
          _picked.add(member.id);
        case FincyPerson(:final member):
          // Already in the grid: pick that tile, never a second one.
          final people = ref.read(peopleProvider).value ?? const <Member>[];
          if (people.any((m) => m.userId == member.userId)) {
            _picked.add(member.userId);
          } else if (!_invitees.any((m) => m.userId == member.userId)) {
            _invitees.add(member);
          }
      }
    });
  }

  Future<void> _create() async {
    final l10n = AppLocalizations.of(context);
    final name = _group.text.trim();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repo = ref.read(splitsRepositoryProvider);
      final people = ref.read(peopleRepositoryProvider);
      final again = _tried;
      _tried = true;
      final friends = [
        for (final id in _picked)
          if (!id.startsWith(pendingIdPrefix)) id,
      ];
      final made = _made ??= await repo.createGroup(
        name,
        friends,
        clientId: _clientId,
        photoFileId: _photoId,
      );
      _createdId = made.id;
      if (again) {
        // An earlier try may have made it from an older form: bring it up to
        // date. Someone invited or in already stays so.
        if (made.name != name) await repo.renameGroup(made.id, name);
        if (made.photoFileId != _photoId) {
          await repo.setGroupPhoto(made.id, _photoId);
        }
        for (final id in friends) {
          await _invite(people, id);
        }
      }
      // The colour on screen is the colour the group keeps.
      final colour = _colour;
      if (colour != null) {
        final deck = await ref.read(dealDeckProvider.future);
        deck.keepAs('group:$_createdId', colour);
      }
      await ref.read(pendingPeopleProvider.notifier).addToGroup(_createdId!, [
        for (final id in _picked)
          if (id.startsWith(pendingIdPrefix)) id,
      ]);
      // Fincy people who are not connected yet are invited, one by one: a
      // person who declined recently or is in already is simply skipped.
      for (final m in [..._invitees]) {
        await _invite(people, m.userId);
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
          _error = _createdId == null
              ? l10n.splitsGroupFailed
              : l10n.splitsGroupInviteFailed;
        });
      }
    }
  }

  Future<void> _invite(PeopleRepository people, String userId) async {
    try {
      await people.inviteToGroup(_createdId!, userId);
    } on ReinviteTooSoon {
      // Skipped: they said no recently.
    } on AlreadyMember {
      // Skipped: they are in.
    }
  }

  bool _matches(String name) =>
      name.toLowerCase().contains(_search.text.trim().toLowerCase());

  /// The group as it will look: its photo or colour, its name and who is in.
  Widget _cover(BuildContext context, List<String> names) {
    final l10n = AppLocalizations.of(context);
    final enabled = !_busy && !_photoUploading;
    final deck = ref.watch(dealDeckProvider).value;
    // Not a colour another of the user's groups has, while there are others.
    final groups = ref.watch(groupsProvider).value ?? const <Group>[];
    final used = [for (final g in groups) ref.groupDealt('group:${g.id}')];
    if (_colour == null && deck != null) _colour = deck.draw(used: used);
    final colour = _colour ?? Dealt.derived('group:new');
    return GroupCover(
      art: GroupArt(groupId: 'new', photoFileId: _photoId, dealt: colour),
      height: _coverHeight,
      child: Padding(
        padding: const EdgeInsets.all(Space.s12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              label: l10n.splitsGroupPhotoLabel,
              container: true,
              explicitChildNodes: true,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: Space.s8,
                runSpacing: Space.s8,
                children: [
                  if (_photoUploading)
                    const SizedBox.square(
                      dimension: Space.minTarget,
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else
                    GroupCoverButton(
                      label: _photoId == null
                          ? l10n.splitsGroupPhotoAdd
                          : l10n.splitsGroupPhotoChange,
                      icon: Icons.photo_camera_outlined,
                      onPressed: enabled ? _pickPhoto : null,
                    ),
                  if (_photoId == null)
                    GroupCoverButton(
                      key: const ValueKey('new-group-colour'),
                      label: l10n.splitsAnotherColour,
                      icon: Icons.refresh_rounded,
                      onPressed: enabled && deck != null
                          ? () => setState(
                              () => _colour = deck.draw(
                                avoid: _colour,
                                used: used,
                              ),
                            )
                          : null,
                    )
                  else
                    GroupCoverButton(
                      label: l10n.splitsRemovePhoto,
                      icon: Icons.delete_outline_rounded,
                      onPressed: enabled
                          ? () => setState(() => _photoId = null)
                          : null,
                    ),
                ],
              ),
            ),
            const SizedBox(height: Space.s48),
            Text(
              _group.text.trim().isEmpty
                  ? l10n.splitsNewGroup
                  : _group.text.trim(),
              maxLines: SplitsTokens.nameLines,
              overflow: TextOverflow.ellipsis,
              style: FincyType.say34,
            ),
            const SizedBox(height: Space.s8),
            CoverFaces(names: names),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final people = ref.watch(peopleProvider);
    final pending = ref.watch(pendingPeopleProvider).value;
    final usage =
        ref.watch(splitDataProvider).value?.usage ?? const SplitUsage();
    final picked = _picked.length + _invitees.length;
    // Only people on Fincy get an invite; the others stay on this phone.
    final invited =
        _picked.where((id) => !id.startsWith(pendingIdPrefix)).length +
        _invitees.length;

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
      // Fincy people and the ones kept on this device, used most first.
      final everyone = orderByUsage<_Entry>(
        [
          for (final m in people.requireValue)
            (id: m.userId, name: m.name, hue: m.orbHue, pending: false),
          for (final m in pending?.members ?? const <PendingMember>[])
            (id: m.id, name: m.name, hue: null, pending: true),
        ],
        (e) => e.id,
        (e) => e.name,
        usage,
      );
      final tiles = <Widget>[
        for (final e in everyone)
          if (_matches(e.name))
            PersonGridTile(
              key: ValueKey('pick-${e.id}'),
              id: e.id,
              name: e.name,
              hue: e.hue,
              note: e.pending ? l10n.splitsNotOnFincy : l10n.splitsOnFincy,
              selected: _picked.contains(e.id),
              dimmed: e.pending && !_picked.contains(e.id),
              onTap: () => _toggle(e.id),
            ),
        for (final m in _invitees)
          if (_matches(m.name))
            PersonGridTile(
              key: ValueKey('pick-${m.userId}'),
              id: m.userId,
              name: m.name,
              hue: m.orbHue,
              note: l10n.splitsOnFincy,
              selected: true,
              onTap: () => setState(() => _invitees.remove(m)),
            ),
      ];
      body = PinnedBody(
        bodySide: PinnedBody.cardSide,
        body: CardLed(
          card: _cover(context, [
            for (final e in everyone)
              if (_picked.contains(e.id)) e.name,
            for (final m in _invitees) m.name,
          ]),
          children: [
            const SizedBox(height: Space.s16),
            TextField(
              controller: _group,
              onChanged: (_) => setState(() {}),
              textCapitalization: TextCapitalization.sentences,
              maxLength: groupNameMaxLength,
              decoration: InputDecoration(
                labelText: l10n.splitsGroupName,
                counterText: '',
              ),
            ),
            const SizedBox(height: Space.s24),
            Row(
              children: [
                Expanded(child: SectionHeader(title: l10n.splitsWhosIn)),
                Text(
                  l10n.splitsPickedCount(picked),
                  style: text.bodyMedium!.copyWith(color: colors.text2),
                ),
              ],
            ),
            const SizedBox(height: Space.s12),
            FincySearchField(
              fieldKey: const ValueKey('new-group-search'),
              controller: _search,
              hint: l10n.splitSearchPeople,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: Space.s12),
            MorphSize(
              child: tiles.isEmpty && _search.text.trim().isNotEmpty
                  ? Text(
                      l10n.splitSearchNoMatch,
                      style: text.bodyMedium!.copyWith(color: colors.text2),
                    )
                  : PersonGrid(children: tiles),
            ),
            const SizedBox(height: Space.s12),
            Wrap(
              spacing: Space.s8,
              children: [
                AddTile(
                  icon: Icons.contacts_outlined,
                  label: l10n.splitsContactsTile,
                  onTap: () => _addPerson(AddPersonStart.contacts),
                ),
                AddTile(
                  icon: Icons.dialpad_rounded,
                  label: l10n.splitsNumberTile,
                  onTap: () => _addPerson(AddPersonStart.number),
                ),
              ],
            ),
          ],
        ),
        actions: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Reveal(
              child: _error == null
                  ? null
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            _error!,
                            style: text.bodyMedium!.copyWith(
                              color: colors.error,
                            ),
                          ),
                        ),
                        const SizedBox(height: Space.s12),
                      ],
                    ),
            ),
            FincyButton(
              label: _group.text.trim().isEmpty
                  ? l10n.splitsGroupNameFirst
                  : invited == 0
                  ? l10n.splitsGroupCreate
                  : l10n.splitsGroupCreateInvite(invited),
              onPressed: _busy || _photoUploading || _group.text.trim().isEmpty
                  ? null
                  : _create,
            ),
          ],
        ),
      );
    }

    return FincyScaffold(
      body: Column(
        children: [
          SplitsHeader(title: l10n.splitsNewGroup),
          Expanded(
            child: Morph(
              fill: true,
              child: KeyedSubtree(key: ValueKey(body.runtimeType), child: body),
            ),
          ),
        ],
      ),
    );
  }
}

typedef _Entry = ({String id, String name, String? hue, bool pending});
