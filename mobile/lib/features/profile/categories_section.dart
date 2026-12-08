import 'package:fincy_engine/fincy_engine.dart' show CustomCategory;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/categories.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/list_row.dart';
import '../categories/category_editor.dart';
import 'profile_frame.dart';

/// Settings › Categories (#111): the categories the user made, with new,
/// rename or restyle, and delete; the built-in ones; the link to the rules.
class CategoriesSection extends ConsumerWidget {
  const CategoriesSection({super.key});

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    CustomCategory category,
  ) async {
    final moveTo = await showCategoryDelete(context, category);
    if (moveTo == null || !context.mounted) return;
    final ok = await runGuarded(
      context,
      () =>
          ref.read(engineProvider).deleteCategory(category.id, moveTo: moveTo),
    );
    if (ok) CustomCategories.remove(category.id);
    // A budget or a payment moved: every total reads again.
    ref.invalidate(customCategoriesProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    // Keeps the label lookup current while this screen is open.
    final mine =
        ref.watch(customCategoriesProvider).value ?? CustomCategories.all;
    return ProfileFrame(
      title: l10n.settingsCategories,
      children: [
        RowGroup(
          title: l10n.categoryYoursTitle,
          rows: [
            if (mine.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.s12),
                child: Text(
                  l10n.categoryYoursEmpty,
                  style: text.bodyMedium!.copyWith(color: colors.text2),
                ),
              ),
            for (final c in mine)
              ListRow(
                key: ValueKey('mine-${c.id}'),
                icon: categoryIcon(c.id),
                iconColor: categoryColor(context, c.id),
                title: c.name,
                onTap: () => showCategoryEditor(context, existing: c),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: l10n.categoryEditTooltip(c.name),
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => showCategoryEditor(context, existing: c),
                    ),
                    IconButton(
                      tooltip: l10n.categoryDeleteTooltip(c.name),
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () => _delete(context, ref, c),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: Space.s12),
        FincyButton(
          key: const ValueKey('category-new'),
          label: l10n.categoryNew,
          kind: FincyButtonKind.secondary,
          icon: Icons.add_rounded,
          onPressed: () => showCategoryEditor(context),
        ),
        RowGroup(
          title: l10n.categoryBuiltInTitle,
          rows: [
            for (final key in kCategories)
              ListRow(title: categoryLabel(l10n, key), icon: categoryIcon(key)),
          ],
        ),
        RowGroup(
          rows: [
            navRow(
              context,
              icon: Icons.tag,
              title: l10n.rulesTitle,
              route: Routes.rules,
            ),
          ],
        ),
      ],
    );
  }
}
