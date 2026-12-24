import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/categories.dart';
import '../../app/providers.dart';
import '../../app/subcategories.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/reveal.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_icon_button.dart';
import '../../widgets/list_row.dart';
import '../../widgets/list_search.dart';
import '../profile/profile_frame.dart' show runGuarded;
import 'category_editor.dart';

/// Opens the sheet that makes a subcategory of [category], or renames
/// [existing]. Saves it itself, so a refused name is shown under the field.
/// Resolves with the saved subcategory, or null when dismissed.
Future<CustomSubcategory?> showSubcategoryEditor(
  BuildContext context,
  String category, {
  CustomSubcategory? existing,
}) {
  final l10n = AppLocalizations.of(context);
  return showFincyBottomSheet<CustomSubcategory>(
    context,
    title: existing == null
        ? l10n.subcategoryNewTitle
        : l10n.subcategoryEditTitle,
    builder: (_) => _SubcategoryEditor(category: category, existing: existing),
  );
}

/// "+ Add" in a picker: a subcategory that is saved is picked.
Future<void> addSubcategory(
  BuildContext context,
  String category,
  ValueChanged<String> onPick,
) async {
  final reduced = MediaQuery.disableAnimationsOf(context);
  final made = await showSubcategoryEditor(context, category);
  if (made == null) return;
  // The pick may start a card flying: not behind a sheet still closing.
  await sheetClosed(reduced: reduced);
  if (context.mounted) onPick(pickOf(category, made.id));
}

/// Settings: the subcategories of [category], with rename and delete for the
/// user's own, and "Add subcategory".
Future<void> showSubcategories(BuildContext context, String category) =>
    showFincyBottomSheet<void>(
      context,
      title: categoryLabel(AppLocalizations.of(context), category),
      builder: (_) => _SubcategoryList(category: category),
    );

class _SubcategoryList extends ConsumerWidget {
  const _SubcategoryList({required this.category});

  final String category;

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    CustomSubcategory sub,
  ) async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmDestructive(
      context,
      title: l10n.categoryDeleteTitle(sub.name),
      goes: l10n.subcategoryDeleteGoes(sub.name),
      stays: l10n.subcategoryDeleteStays(categoryLabel(l10n, category)),
      confirmLabel: l10n.subcategoryDeleteAction,
      cancelLabel: l10n.cancel,
    );
    if (!ok || !context.mounted) return;
    final deleted = await runGuarded(
      context,
      () => ref.read(engineProvider).deleteSubcategory(sub.id),
    );
    if (deleted) CustomSubcategories.remove(sub.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    ref.watch(customSubcategoriesProvider);
    final subs = subcategoriesOf(category);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Reveal(
          child: subs.isEmpty
              ? Text(
                  l10n.subcategoryEmpty,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium!.copyWith(color: colors.text2),
                )
              : null,
        ),
        ListSearch<String>(
          items: subs,
          text: (id) =>
              CustomSubcategories.of(id)?.name ??
              subcategoryLabel(l10n, category, id),
          builder: (context, shown) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final id in shown)
                if (CustomSubcategories.of(id) case final own?)
                  Row(
                    children: [
                      Expanded(child: ListRow(title: own.name)),
                      FincyIconButton(
                        label: l10n.categoryEditTooltip(own.name),
                        icon: Icons.edit_outlined,
                        onPressed: () => showSubcategoryEditor(
                          context,
                          category,
                          existing: own,
                        ),
                      ),
                      FincyIconButton(
                        label: l10n.categoryDeleteTooltip(own.name),
                        icon: Icons.delete_outline_rounded,
                        onPressed: () => _delete(context, ref, own),
                      ),
                    ],
                  )
                else
                  ListRow(title: subcategoryLabel(l10n, category, id)),
            ],
          ),
        ),
        const SizedBox(height: Space.s16),
        FincyButton(
          key: const ValueKey('subcategory-add'),
          label: l10n.subcategoryAddAction,
          kind: FincyButtonKind.secondary,
          icon: Icons.add_rounded,
          onPressed: () => showSubcategoryEditor(context, category),
        ),
      ],
    );
  }
}

class _SubcategoryEditor extends ConsumerStatefulWidget {
  const _SubcategoryEditor({required this.category, this.existing});

  final String category;
  final CustomSubcategory? existing;

  @override
  ConsumerState<_SubcategoryEditor> createState() => _SubcategoryEditorState();
}

class _SubcategoryEditorState extends ConsumerState<_SubcategoryEditor> {
  late final _name = TextEditingController(text: widget.existing?.name);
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
    final category = widget.category;
    final existing = widget.existing;
    // The built-in names of this category are taken too, except the one a
    // subcategory made before the built-in one has already.
    final reserved = {
      for (final key in subcategoryKeys[category] ?? const <String>[])
        if (subcategoryLabel(l10n, category, key).toLowerCase() !=
            existing?.name.toLowerCase())
          subcategoryLabel(l10n, category, key),
    };
    setState(() => _saving = true);
    try {
      final CustomSubcategory saved;
      if (existing == null) {
        saved = await engine.createSubcategory(
          category: category,
          name: _name.text,
          reservedNames: reserved,
        );
      } else {
        await engine.renameSubcategory(
          existing.id,
          name: _name.text,
          reservedNames: reserved,
        );
        saved = (await engine.customSubcategories()).firstWhere(
          (s) => s.id == existing.id,
        );
      }
      CustomSubcategories.put(saved);
      if (mounted) navigator.pop(saved);
    } on CategoryException catch (e) {
      _fail(categoryProblemText(l10n, e.problem));
    } on Object {
      _fail(l10n.profileActionFailed);
    }
  }

  void _fail(String error) {
    if (!mounted) return;
    setState(() {
      _saving = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CategoryNameField(
          fieldKey: const ValueKey('subcategory-name'),
          controller: _name,
          error: _error,
          autofocus: true,
          onChanged: () => setState(() => _error = null),
        ),
        const SizedBox(height: Space.s16),
        FincyButton(
          key: const ValueKey('subcategory-save'),
          label: l10n.categorySave,
          busy: _saving,
          onPressed: _saving ? null : _save,
        ),
      ],
    );
  }
}
