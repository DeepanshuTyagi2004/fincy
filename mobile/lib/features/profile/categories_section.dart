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
import '../../app/theme/control_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../widgets/app_tile.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/list_search.dart';
import '../../widgets/morph.dart';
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
    (String, VoidCallback)? counted(String key) {
      if (entries == null) return null;
      final now = ref.read(nowProvider);
      final route = periodListRoute(month, category: key);
      final count = filterEntries(
        entries,
        TransactionFilter.fromQuery(Uri.parse(route).queryParameters),
        now,
      ).length;
      return (
        l10n.categoryPayments(
          count,
          monthName(
            istNow(now).month,
            Localizations.localeOf(context).toString(),
          ),
        ),
        () => context.push(route),
      );
    }

    return ProfileFrame(
      title: l10n.settingsCategories,
      children: [
        // One search over the user's own and the built-in ones.
        ListSearch<({String key, String name, CustomCategory? own})>(
          items: [
            for (final c in mine) (key: c.id, name: c.name, own: c),
            for (final key in kCategories)
              (key: key, name: categoryLabel(l10n, key), own: null),
          ],
          text: (c) => c.name,
          builder: (context, shown) {
            final own = [for (final c in shown) ?c.own];
            final builtIn = [
              for (final c in shown)
                if (c.own == null) c,
            ];
            return MorphSize(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (mine.isEmpty || own.isNotEmpty)
                    RowGroup(
                      title: l10n.categoryYoursTitle,
                      rows: [
                        if (mine.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: Space.s12,
                            ),
                            child: Text(
                              l10n.categoryYoursEmpty,
                              style: text.bodyMedium!.copyWith(
                                color: colors.text2,
                              ),
                            ),
                          ),
                        for (final c in own)
                          // Three buttons are more than a row's trailing share:
                          // they sit beside the row.
                          _CategoryRow(
                            key: ValueKey('mine-${c.id}'),
                            category: c.id,
                            name: c.name,
                            count: counted(c.id),
                            onTap: () =>
                                showCategoryEditor(context, existing: c),
                            actions: [
                              IconButton(
                                tooltip: l10n.subcategoryListTooltip(c.name),
                                icon: const Icon(Icons.account_tree_outlined),
                                onPressed: () =>
                                    showSubcategories(context, c.id),
                              ),
                              IconButton(
                                tooltip: l10n.categoryEditTooltip(c.name),
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () =>
                                    showCategoryEditor(context, existing: c),
                              ),
                              IconButton(
                                tooltip: l10n.categoryDeleteTooltip(c.name),
                                icon: const Icon(Icons.delete_outline_rounded),
                                onPressed: () => _delete(context, ref, c),
                              ),
                            ],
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
                  if (builtIn.isNotEmpty)
                    RowGroup(
                      title: l10n.categoryBuiltInTitle,
                      rows: [
                        for (final c in builtIn)
                          _CategoryRow(
                            key: ValueKey('builtin-${c.key}'),
                            category: c.key,
                            name: c.name,
                            count: counted(c.key),
                            onTap: () => showSubcategories(context, c.key),
                            actions: [
                              IconButton(
                                tooltip: l10n.subcategoryListTooltip(c.name),
                                icon: Icon(
                                  Icons.chevron_right,
                                  color: colors.text3,
                                ),
                                onPressed: () =>
                                    showSubcategories(context, c.key),
                              ),
                            ],
                          ),
                      ],
                    ),
                ],
              ),
            );
          },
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

/// A category: its tile, name and, under the name, how many payments it has
/// this month. The count is its own target, opening that list; the rest of
/// the row does what the row did.
class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    super.key,
    required this.category,
    required this.name,
    required this.count,
    required this.onTap,
    required this.actions,
  });

  final String category;
  final String name;

  /// What the line says and opens; null while the payments are unread.
  final (String, VoidCallback)? count;
  final VoidCallback onTap;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Semantics(
            container: true,
            button: true,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.only(top: Space.s8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FincyAppTile.icon(
                      categoryIcon(category),
                      category: category,
                    ),
                    const SizedBox(width: ControlTokens.rowGap),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: Sizes.payeeMaxLines,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleMedium,
                          ),
                          if (count case (final label, final open))
                            Semantics(
                              container: true,
                              button: true,
                              child: InkWell(
                                key: ValueKey('count-$category'),
                                onTap: open,
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minHeight: Space.minTarget,
                                    minWidth: Space.minTarget,
                                  ),
                                  child: Text(
                                    label,
                                    style: text.bodySmall!.copyWith(
                                      color: context.fincyColors.soft,
                                    ),
                                  ),
                                ),
                              ),
                            )
                          else
                            const SizedBox(height: Space.minTarget),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        for (final action in actions)
          Padding(
            padding: const EdgeInsets.only(top: Space.s8),
            child: action,
          ),
      ],
    );
  }
}
