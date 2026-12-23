import 'package:fincy_engine/fincy_engine.dart' show CustomCategory;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/categories.dart';
import '../../app/providers.dart';
import '../../app/format.dart';
import '../insights/compare_periods.dart';
import '../transactions/transaction_filter.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/list_row.dart';
import '../categories/category_editor.dart';
import '../categories/subcategory_editor.dart';
import 'profile_frame.dart';

/// Settings › Categories (#111): the categories the user made, with new,
/// rename or restyle, and delete; the built-in ones; the link to the rules.
/// Every category opens its subcategories.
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
    final entries = ref.watch(ledgerProvider).value;
    final month = monthSoFarRange(ref.watch(nowProvider));
    // The same filter as the list the count opens, so the two agree.
    Widget counted(String key, Widget row) {
      if (entries == null) return row;
      final now = ref.read(nowProvider);
      final route = periodListRoute(month, category: key);
      final count = filterEntries(
        entries,
        TransactionFilter.fromQuery(Uri.parse(route).queryParameters),
        now,
      ).length;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          row,
          FincyButton(
            key: ValueKey('count-$key'),
            label: l10n.categoryPayments(
              count,
              monthName(
                istNow(now).month,
                Localizations.localeOf(context).toString(),
              ),
            ),
            kind: FincyButtonKind.text,
            expand: false,
            onPressed: () => context.push(route),
          ),
        ],
      );
    }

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
              // Three buttons are more than a row's trailing share: they sit
              // beside the row.
              counted(
                c.id,
                Row(
                  key: ValueKey('mine-${c.id}'),
                  children: [
                    Expanded(
                      child: ListRow(
                        icon: categoryIcon(c.id),
                        iconColor: categoryColor(context, c.id),
                        title: c.name,
                        onTap: () => showCategoryEditor(context, existing: c),
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.subcategoryListTooltip(c.name),
                      icon: const Icon(Icons.account_tree_outlined),
                      onPressed: () => showSubcategories(context, c.id),
                    ),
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
              counted(
                key,
                ListRow(
                  key: ValueKey('builtin-$key'),
                  title: categoryLabel(l10n, key),
                  icon: categoryIcon(key),
                  trailing: Icon(Icons.chevron_right, color: colors.text3),
                  onTap: () => showSubcategories(context, key),
                ),
              ),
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
