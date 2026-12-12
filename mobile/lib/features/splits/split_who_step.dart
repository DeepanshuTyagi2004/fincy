import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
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
        child: TextField(
          key: key,
          controller: controller,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: const Icon(Icons.search_rounded),
          ),
          onChanged: (_) => setState(() {}),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final groups = [
      for (final g in widget.groups)
        if (_matches(g.name, _groupQuery.text)) g,
    ];
    final people = [
      for (final p in widget.people)
        if (_matches(p.name, _peopleQuery.text)) p,
    ];
    Widget noMatch() => Padding(
      padding: const EdgeInsets.only(bottom: Space.s8),
      child: Text(
        l10n.splitSearchNoMatch,
        style: text.bodyMedium!.copyWith(color: colors.text2),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.groups.isNotEmpty) ...[
          const SizedBox(height: Space.s24),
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
            Wrap(
              spacing: Space.s8,
              runSpacing: Space.s8,
              children: [
                for (final g in groups)
                  FilterChip(
                    label: Text(g.name),
                    selected: widget.groupId == g.id,
                    onSelected: (on) => widget.onGroup(on ? g.id : null),
                  ),
              ],
            ),
        ],
        if (widget.deviceOnly) ...[
          const SizedBox(height: Space.s24),
          Text(
            l10n.splitsDeviceOnlyPeople,
            style: text.bodyMedium!.copyWith(color: colors.text2),
          ),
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
            for (final p in people)
              FilterChip(
                avatar: PersonOrb(
                  id: p.id,
                  hue: p.hue,
                  size: SplitsTokens.chipOrb,
                ),
                // Someone not on Fincy yet says so on the chip itself.
                label: p.pending || p.leftGroup
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.name),
                          Text(
                            p.pending
                                ? l10n.splitsNotOnFincy
                                : l10n.splitsLeftGroup,
                            style: text.labelSmall!.copyWith(
                              color: colors.text2,
                            ),
                          ),
                        ],
                      )
                    : Text(p.name),
                selected: p.selected,
                onSelected: (_) => widget.onPerson(p.id),
              ),
            if (widget.onAddPerson != null)
              ActionChip(
                avatar: const Icon(Icons.person_add_alt_1_rounded),
                label: Text(l10n.splitsAddPerson),
                onPressed: widget.onAddPerson,
              ),
          ],
        ),
      ],
    );
  }
}
