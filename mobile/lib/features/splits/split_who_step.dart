import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/fincy_segmented.dart';
import '../../widgets/list_row.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/search_field.dart';
import '../../widgets/section_header.dart';
import 'group_avatar.dart';
import 'person_grid.dart';
import 'split_form_popup.dart' show SplitFacePlaceholder;
import 'splits_models.dart';

/// One person on the Who step. [selected] says whether they are in the split.
class SplitWhoPerson {
  const SplitWhoPerson({
    required this.id,
    required this.name,
    required this.hue,
    required this.selected,
    this.pending = false,
    this.leftGroup = false,
  });

  final String id;
  final String name;
  final String? hue;
  final bool selected;

  /// Not on Fincy yet: kept on this device, and must join before a save.
  final bool pending;

  /// On the split being edited but no longer a member of its group.
  final bool leftGroup;
}

bool _matches(String name, String query) =>
    name.toLowerCase().contains(query.trim().toLowerCase());

/// The Who step: Groups (one at most, with search) and People (search, a
/// check each). Picking a group limits People to its members, all selected;
/// each can be taken off, and nobody else is offered (a split is a group's or
/// individuals', never a mix). [groups] and [people] arrive in display order
/// (most used first): this only filters them.
class SplitWhoStep extends StatefulWidget {
  const SplitWhoStep({
    super.key,
    required this.groups,
    required this.groupId,
    required this.onGroup,
    required this.people,
    required this.onPerson,
    required this.onContacts,
    required this.waiting,
    required this.deviceOnly,
    this.showSearch = true,
    this.tabbed = false,
    this.me,
    this.groupMembers = const {},
  });

  final List<Group> groups;
  final String? groupId;

  /// The picked group's id, or null when the picked group is tapped again.
  final ValueChanged<String?> onGroup;

  final List<SplitWhoPerson> people;
  final ValueChanged<String> onPerson;

  /// Opens the phone's own contact list to add someone; null (a group is
  /// picked) hides the action.
  final VoidCallback? onContacts;

  /// The server's people are still loading: blanks show in their place.
  final bool waiting;

  /// The server's part could not be read: only this device's people are shown.
  final bool deviceOnly;
  final bool showSearch;

  /// The payment popup: Group and People under tabs, groups as rows.
  final bool tabbed;

  /// The user's name, for their face; "You" when not saved.
  final String? me;

  /// The members' names of the groups already read, for their faces.
  final Map<String, List<String>> groupMembers;

  @override
  State<SplitWhoStep> createState() => _SplitWhoStepState();
}

class _SplitWhoStepState extends State<SplitWhoStep> {
  final _groupQuery = TextEditingController();
  final _peopleQuery = TextEditingController();

  /// Tabbed: 0 is Group, 1 is People. Coming back to the step shows what
  /// was picked.
  late int _tab =
      widget.groupId == null &&
          (widget.groups.isEmpty || widget.people.any((p) => p.selected))
      ? 1
      : 0;

  @override
  void dispose() {
    _groupQuery.dispose();
    _peopleQuery.dispose();
    super.dispose();
  }

  Widget _search(Key key, TextEditingController controller, String hint) =>
      Padding(
        padding: const EdgeInsets.only(bottom: Space.s12),
        child: FincySearchField(
          fieldKey: key,
          hint: hint,
          controller: controller,
          onChanged: (_) => setState(() {}),
        ),
      );

  /// The picked group as one coloured card with who is in it.
  Widget _picked(AppLocalizations l10n, Group group) {
    final names = [
      for (final p in widget.people)
        if (p.selected) p.name,
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s12),
      child: GroupCover(
        key: const ValueKey('split-who-group-card'),
        art: GroupArt(groupId: group.id, photoFileId: group.photoFileId),
        height: SplitsTokens.groupPickHeight,
        child: Padding(
          padding: const EdgeInsets.all(Space.screen),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CoverFaces(
                names: [
                  widget.me ?? l10n.splitsYou,
                  ...names,
                ].take(SplitsTokens.maxStack).toList(),
              ),
              const SizedBox(height: Space.s12),
              Text(group.name, style: FincyType.heading),
              const SizedBox(height: Space.s4),
              Text([l10n.splitsYou, ...names].join(', '), style: FincyType.s),
            ],
          ),
        ),
      ),
    );
  }

  /// A group as the Splits page draws it, under its photo or its own colour,
  /// only shorter; the picked one has a ring and a tick.
  Widget _groupCard(AppLocalizations l10n, Group g) {
    final on = widget.groupId == g.id;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return Semantics(
      button: true,
      selected: on,
      child: FincyCard(
        key: ValueKey('split-group-${g.id}'),
        selected: on,
        onTap: () => widget.onGroup(on ? null : g.id),
        child: GroupCover(
          art: GroupArt(groupId: g.id, photoFileId: g.photoFileId),
          width:
              SplitsTokens.groupCardWidth *
              scale.clamp(1, SplitsTokens.coverMaxScale),
          height: SplitsTokens.groupPickHeight,
          child: Padding(
            padding: const EdgeInsets.all(Space.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (on) const Icon(Icons.check_circle_rounded),
                Text(
                  g.name,
                  maxLines: SplitsTokens.nameLines,
                  overflow: TextOverflow.ellipsis,
                  style: FincyType.body,
                ),
                Text(l10n.splitGroupPeople(g.memberCount), style: FincyType.s),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final soft = FincyType.p.copyWith(color: colors.soft);
    final groups = [
      for (final g in widget.groups)
        if (_matches(g.name, _groupQuery.text)) g,
    ];
    final people = [
      for (final p in widget.people)
        if (_matches(p.name, _peopleQuery.text)) p,
    ];
    final picked = widget.groups
        .where((g) => g.id == widget.groupId)
        .firstOrNull;
    Widget noMatch() => Padding(
      padding: const EdgeInsets.only(bottom: Space.s8),
      child: Text(l10n.splitSearchNoMatch, style: soft),
    );
    // A face with the name under it. Someone just picked who is not on Fincy
    // yet, or gone from the group, says so.
    Widget person(SplitWhoPerson p) => PersonGridTile(
      key: ValueKey('split-person-${p.id}'),
      id: p.id,
      name: p.name,
      hue: p.hue,
      note: p.pending
          ? l10n.splitsNotOnFincy
          : p.leftGroup
          ? l10n.splitsLeftGroup
          : null,
      dashed: p.pending,
      selected: p.selected,
      onTap: () => widget.onPerson(p.id),
    );
    final faces = [
      if (widget.waiting)
        for (var i = 0; i < 3; i++) const SplitFacePlaceholder(),
      for (final p in people) person(p),
    ];

    final tabbed = widget.tabbed && widget.groups.isNotEmpty;
    final onGroups = tabbed && _tab == 0;
    Widget groupRow(Group g) => ListRow(
      key: ValueKey('split-group-${g.id}'),
      leading: GroupAvatar(
        groupId: g.id,
        photoFileId: g.photoFileId,
        size: SplitsTokens.rowOrb,
      ),
      title: g.name,
      subtitle:
          widget.groupMembers[g.id]?.join(', ') ??
          l10n.splitGroupPeople(g.memberCount),
      selected: widget.groupId == g.id,
      keepChildSemantics: true,
      onTap: () => widget.onGroup(widget.groupId == g.id ? null : g.id),
    );
    // Under tabs the people show on their tab, or under the picked group.
    final showPeople = !onGroups || picked != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (tabbed) ...[
          const SizedBox(height: Space.s16),
          FincySegmented(
            keyPrefix: 'split-who-tab',
            labels: [l10n.splitWhoGroup, l10n.splitsPickPeople],
            selected: _tab,
            onChanged: (i) {
              // People are picked one by one: the group is let go.
              if (i == 1 && widget.groupId != null) widget.onGroup(null);
              setState(() => _tab = i);
            },
          ),
          const SizedBox(height: Space.s12),
        ],
        Morph(
          child: KeyedSubtree(
            key: ValueKey(onGroups),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (onGroups) ...[
                  if (widget.showSearch)
                    _search(
                      const ValueKey('split-search-groups'),
                      _groupQuery,
                      l10n.splitSearchGroups,
                    ),
                  if (groups.isEmpty)
                    noMatch()
                  else
                    for (final g in groups)
                      if (picked == null || g.id == picked.id) groupRow(g),
                ],
                if (!tabbed && widget.groups.isNotEmpty) ...[
                  const SizedBox(height: Space.s24),
                  Reveal(child: picked == null ? null : _picked(l10n, picked)),
                  SectionHeader(title: l10n.splitsPickGroup),
                  const SizedBox(height: Space.s12),
                  if (widget.showSearch)
                    _search(
                      const ValueKey('split-search-groups'),
                      _groupQuery,
                      l10n.splitSearchGroups,
                    ),
                  if (groups.isEmpty)
                    noMatch()
                  else
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final g in groups)
                              Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  end: Space.s8,
                                ),
                                child: _groupCard(l10n, g),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
                Reveal(
                  child: !widget.deviceOnly
                      ? null
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: Space.s24),
                            Text(l10n.splitsDeviceOnlyPeople, style: soft),
                          ],
                        ),
                ),
                if (showPeople) ...[
                  SizedBox(height: tabbed ? Space.s12 : Space.s24),
                  if (!tabbed) ...[
                    SectionHeader(title: l10n.splitsPickPeople),
                    const SizedBox(height: Space.s12),
                  ],
                  if (widget.showSearch && !onGroups)
                    _search(
                      const ValueKey('split-search-people'),
                      _peopleQuery,
                      l10n.splitSearchPeople,
                    ),
                  if (!widget.waiting &&
                      people.isEmpty &&
                      widget.people.isNotEmpty)
                    noMatch(),
                  // People on Fincy from earlier splits, in one row that slides
                  // sideways, with anyone just picked from the contacts. A picked
                  // group's members all show, to be taken off the split.
                  if (widget.groupId == null)
                    SingleChildScrollView(
                      key: const ValueKey('split-people-row'),
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: Space.s8,
                        children: faces,
                      ),
                    )
                  else
                    Wrap(
                      spacing: Space.s8,
                      runSpacing: Space.s8,
                      children: faces,
                    ),
                  if (widget.onContacts != null) ...[
                    const SizedBox(height: Space.s8),
                    ListRow(
                      key: const ValueKey('split-contacts'),
                      icon: Icons.contacts_outlined,
                      title: l10n.splitContacts,
                      subtitle: l10n.splitContactsHint,
                      chevron: true,
                      onTap: widget.onContacts,
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
