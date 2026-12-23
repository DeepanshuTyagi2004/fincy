import 'dart:math' as math;

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/categories.dart';
import '../../app/providers.dart';
import '../../app/theme/category_tokens.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/list_row.dart';

/// Why a category or subcategory name was refused.
String categoryProblemText(AppLocalizations l10n, CategoryProblem problem) =>
    switch (problem) {
      CategoryProblem.empty => l10n.categoryErrorEmpty,
      CategoryProblem.tooLong => l10n.categoryErrorTooLong,
      CategoryProblem.duplicate => l10n.categoryErrorDuplicate,
      CategoryProblem.unknown => l10n.profileActionFailed,
    };

/// The name field of the category and subcategory editors: a counter up to
/// the longest name, and [error] under it.
class CategoryNameField extends StatelessWidget {
  const CategoryNameField({
    super.key,
    this.fieldKey,
    required this.controller,
    required this.error,
    required this.onChanged,
    this.autofocus = false,
  });

  /// The key of the text field itself.
  final Key? fieldKey;
  final TextEditingController controller;
  final String? error;
  final VoidCallback onChanged;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return TextField(
      key: fieldKey,
      controller: controller,
      autofocus: autofocus,
      maxLength: maxCategoryNameLength,
      textCapitalization: TextCapitalization.sentences,
      onChanged: (_) => onChanged(),
      buildCounter:
          (
            context, {
            required currentLength,
            required isFocused,
            required maxLength,
          }) => Text(
            l10n.categoryNameCounter(currentLength, maxLength ?? 0),
            style: text.bodySmall!.copyWith(color: colors.text3),
          ),
      decoration: InputDecoration(
        labelText: l10n.categoryNameLabel,
        errorText: error,
      ),
    );
  }
}

/// Opens the sheet that makes a category, or changes [existing]. Saves it
/// itself, so a refused name is shown under the field. Resolves with the
/// saved category, or null when dismissed. A new category starts with
/// [initialName] in the name field.
Future<CustomCategory?> showCategoryEditor(
  BuildContext context, {
  CustomCategory? existing,
  String? initialName,
}) {
  final l10n = AppLocalizations.of(context);
  return showFincyBottomSheet<CustomCategory>(
    context,
    title: existing == null
        ? l10n.categoryEditorNewTitle
        : l10n.categoryEditorEditTitle,
    builder: (_) =>
        _CategoryEditor(existing: existing, initialName: initialName),
  );
}

/// Asks where the payments of [category] go once it is deleted. Resolves with
/// the category key to move them to (default `other`), or null when
/// dismissed.
Future<String?> showCategoryDelete(
  BuildContext context,
  CustomCategory category,
) {
  final l10n = AppLocalizations.of(context);
  return showFincyBottomSheet<String>(
    context,
    title: l10n.categoryDeleteTitle(category.name),
    builder: (_) => _DeleteChoice(category: category),
  );
}

class _CategoryEditor extends ConsumerStatefulWidget {
  const _CategoryEditor({this.existing, this.initialName});

  final CustomCategory? existing;
  final String? initialName;

  @override
  ConsumerState<_CategoryEditor> createState() => _CategoryEditorState();
}

class _CategoryEditorState extends ConsumerState<_CategoryEditor> {
  late final _name = TextEditingController(
    text: widget.existing?.name ?? widget.initialName,
  );
  late String _icon = widget.existing?.icon ?? kDefaultCategoryIcon;
  late int _colour = widget.existing?.colorIndex ?? 0;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    final engine = ref.read(engineProvider);
    final existing = widget.existing;
    // A category made before a built-in one took its name keeps that name.
    final reserved = {
      for (final c in kCategories)
        if (categoryLabel(l10n, c).toLowerCase() !=
            existing?.name.toLowerCase())
          categoryLabel(l10n, c),
    };
    setState(() => _saving = true);
    try {
      final saved = existing == null
          ? await engine.createCategory(
              name: _name.text,
              icon: _icon,
              colorIndex: _colour,
              reservedNames: reserved,
            )
          : await _rename(engine, existing, reserved);
      CustomCategories.put(saved);
      if (mounted) navigator.pop(saved);
    } on CategoryException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = categoryProblemText(l10n, e.problem);
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = l10n.profileActionFailed;
        });
      }
    }
  }

  Future<CustomCategory> _rename(
    FincyEngine engine,
    CustomCategory existing,
    Set<String> reserved,
  ) async {
    await engine.updateCategory(
      existing.id,
      name: _name.text,
      icon: _icon,
      colorIndex: _colour,
      reservedNames: reserved,
    );
    return (await engine.customCategories()).firstWhere(
      (c) => c.id == existing.id,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final brightness = Theme.of(context).brightness;
    final tint = CategoryPalette.of(brightness, _colour);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CategoryNameField(
          fieldKey: const ValueKey('category-name'),
          controller: _name,
          error: _error,
          onChanged: () => setState(() => _error = null),
        ),
        const SizedBox(height: Space.s8),
        Text(l10n.categoryIconTitle, style: text.titleSmall),
        const SizedBox(height: Space.s8),
        _ChoiceGrid(
          children: [
            for (final key in kCategoryIcons.keys)
              _Choice(
                key: ValueKey('cat-icon-$key'),
                label: l10n.categoryIconOption(
                  kCategoryIcons.keys.toList().indexOf(key) + 1,
                ),
                selected: key == _icon,
                onTap: () => setState(() => _icon = key),
                child: Icon(
                  kCategoryIcons[key],
                  size: Sizes.tileIcon,
                  color: key == _icon ? tint : colors.text2,
                ),
              ),
          ],
        ),
        const SizedBox(height: Space.s16),
        Text(l10n.categoryColourTitle, style: text.titleSmall),
        const SizedBox(height: Space.s8),
        _ChoiceGrid(
          children: [
            for (var i = 0; i < CategoryPalette.length; i++)
              _Choice(
                key: ValueKey('cat-colour-$i'),
                label: l10n.categoryColourOption(i + 1),
                selected: i == _colour,
                onTap: () => setState(() => _colour = i),
                child: Icon(
                  i == _colour
                      ? Icons.check_circle_rounded
                      : Icons.circle_rounded,
                  size: Sizes.tileIcon,
                  color: CategoryPalette.of(brightness, i),
                ),
              ),
          ],
        ),
        const SizedBox(height: Space.s24),
        FincyButton(
          label: l10n.categorySave,
          busy: _saving,
          onPressed: _saving ? null : _save,
        ),
      ],
    );
  }
}

/// One round choice (an icon or a colour), [selected] marked.
class _Choice extends StatelessWidget {
  const _Choice({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    excludeSemantics: true,
    label: label,
    onTap: onTap,
    child: FincyCard(
      radius: Radii.pill,
      selected: selected,
      onTap: onTap,
      child: Center(child: child),
    ),
  );
}

/// Square [_Choice] cells in as many columns as keep each one at least
/// [Space.minTarget] wide. The cells share the width evenly, so the grid's
/// edges line up with the fields around it at any screen width.
class _ChoiceGrid extends StatelessWidget {
  const _ChoiceGrid({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = math.max(
        1,
        ((box.maxWidth + Space.s8) / (Space.minTarget + Space.s8)).floor(),
      );
      return GridView.count(
        crossAxisCount: columns,
        mainAxisSpacing: Space.s8,
        crossAxisSpacing: Space.s8,
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        children: children,
      );
    },
  );
}

class _DeleteChoice extends StatefulWidget {
  const _DeleteChoice({required this.category});

  final CustomCategory category;

  @override
  State<_DeleteChoice> createState() => _DeleteChoiceState();
}

class _DeleteChoiceState extends State<_DeleteChoice> {
  String _moveTo = 'other';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.categoryDeleteMessage,
          style: text.bodyMedium!.copyWith(color: colors.text2),
        ),
        const SizedBox(height: Space.s16),
        Text(l10n.categoryMoveToTitle, style: text.titleSmall),
        for (final key in allCategories().where((c) => c != widget.category.id))
          ListRow(
            key: ValueKey('move-$key'),
            icon: categoryIcon(key),
            title: categoryLabel(l10n, key),
            trailing: Icon(
              key == _moveTo
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: key == _moveTo ? colors.accent : colors.text3,
            ),
            onTap: () => setState(() => _moveTo = key),
          ),
        const SizedBox(height: Space.s16),
        FincyButton(
          label: l10n.categoryDeleteAction,
          kind: FincyButtonKind.destructive,
          onPressed: () => Navigator.of(context).pop(_moveTo),
        ),
      ],
    );
  }
}
