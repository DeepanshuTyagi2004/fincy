import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/dealt.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/asking_card.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/fincy_chip.dart';
import '../../widgets/search_field.dart';
import '../../widgets/section_header.dart';
import 'split_form_popup.dart' show SplitChipPlaceholder;
import 'splits_models.dart';
import 'splits_widgets.dart' show PersonOrb;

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
    required this.onAddPerson,
    required this.waiting,
    required this.deviceOnly,
    this.showSearch = true,
  });

  final List<Group> groups;
  final String? groupId;

  /// The picked group's id, or null when the picked group is tapped again.
  final ValueChanged<String?> onGroup;

  final List<SplitWhoPerson> people;
  final ValueChanged<String> onPerson;

  /// Adds a person; null (a group is picked) hides the action.
  final VoidCallback? onAddPerson;

  /// The server's people are still loading: blanks show in their place.
  final bool waiting;

  /// The server's part could not be read: only this device's people are shown.
  final bool deviceOnly;
  final bool showSearch;

  @override
  State<SplitWhoStep> createState() => _SplitWhoStepState();
}

class _SplitWhoStepState extends State<SplitWhoStep> {
  final _groupQuery = TextEditingController();
  final _peopleQuery = TextEditingController();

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
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.card),
        child: Consumer(
          builder: (context, ref, _) => AskingCard(
            key: const ValueKey('split-who-group-card'),
            dealt: ref.watch(groupDealtProvider('group:${group.id}')),
            minHeight: 0,
            header: ExcludeSemantics(
              child: Wrap(
                spacing: Space.s4,
                children: [
                  for (final n in names.take(SplitsTokens.maxStack))
                    PersonOrb(id: n, name: n, size: SplitsTokens.rowOrb),
                ],
              ),
            ),
            title: group.name,
            body: [l10n.splitsYou, ...names].join(', '),
          ),
        ),
      ),
    );
  }

  Widget _groupCard(AppLocalizations l10n, Group g) {
    final colors = context.fincyColors;
    final on = widget.groupId == g.id;
    return Semantics(
      button: true,
      selected: on,
      child: FincyCard(
        key: ValueKey('split-group-${g.id}'),
        selected: on,
        padding: FincyCard.inset,
        onTap: () => widget.onGroup(on ? null : g.id),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: SplitsTokens.groupCardWidth,
            minHeight: Space.minTarget,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(g.name, style: FincyType.body),
              Text(
                l10n.splitGroupPeople(g.memberCount),
                style: FincyType.s.copyWith(color: colors.soft),
              ),
            ],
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
    // Someone not on Fincy yet, or gone from the group, says so under the chip.
    String? status(SplitWhoPerson p) => p.pending
        ? l10n.splitsNotOnFincy
        : p.leftGroup
        ? l10n.splitsLeftGroup
        : null;
    Widget person(SplitWhoPerson p) {
      final says = status(p);
      final chip = FincyChip(
        key: ValueKey('split-person-${p.id}'),
        label: p.name,
        semanticsLabel: says == null ? p.name : '${p.name}, $says',
        icon: p.selected ? Icons.check_rounded : null,
        selected: p.selected,
        onTap: () => widget.onPerson(p.id),
      );
      return says == null
          ? chip
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                chip,
                ExcludeSemantics(
                  child: Text(
                    says,
                    style: FincyType.s.copyWith(color: colors.soft),
                  ),
                ),
              ],
            );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.groups.isNotEmpty) ...[
          const SizedBox(height: Space.s24),
          if (picked != null) _picked(l10n, picked),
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
        if (widget.deviceOnly) ...[
          const SizedBox(height: Space.s24),
          Text(l10n.splitsDeviceOnlyPeople, style: soft),
        ],
        const SizedBox(height: Space.s24),
        SectionHeader(title: l10n.splitsPickPeople),
        const SizedBox(height: Space.s12),
        if (widget.showSearch)
          _search(
            const ValueKey('split-search-people'),
            _peopleQuery,
            l10n.splitSearchPeople,
          ),
        if (!widget.waiting && people.isEmpty && widget.people.isNotEmpty)
          noMatch(),
        Wrap(
          spacing: Space.s8,
          runSpacing: Space.s8,
          children: [
            if (widget.waiting)
              for (var i = 0; i < 3; i++) const SplitChipPlaceholder(),
            for (final p in people) person(p),
            if (widget.onAddPerson != null)
              FincyChip(
                key: const ValueKey('split-add-person'),
                label: l10n.splitsAddPerson,
                icon: Icons.add_rounded,
                onTap: widget.onAddPerson!,
              ),
          ],
        ),
      ],
    );
  }
}
