import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/frame_tokens.dart';
import '../../app/auth/entitlement.dart';
import '../../app/categories.dart';
import '../../app/category_order.dart';
import '../../app/subcategories.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/insights_tokens.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/profile_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../insights/compare_periods.dart';
import '../../widgets/drawer_wrap.dart';
import '../../widgets/control_tap.dart';
import '../../widgets/cover_card.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/app_tile.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/list_search.dart';
import '../../widgets/list_row.dart';
import '../../widgets/locked_card.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/section_header.dart';
import '../../widgets/silk_columns.dart';
import '../../widgets/states.dart';
import '../../widgets/thread_meter.dart';
import '../categories/category_editor.dart';
import '../categories/category_picker.dart';
import '../categories/subcategory_chips.dart';
import '../categories/subcategory_editor.dart';
import 'ledger_insights.dart';
import 'profile_frame.dart';
import 'profile_providers.dart';

/// The rules Fincy learned from the user's corrections: remove one, or add
/// one by naming a payee or UPI ID and a category.
class RulesPage extends ConsumerStatefulWidget {
  const RulesPage({super.key});

  @override
  ConsumerState<RulesPage> createState() => _RulesPageState();
}

class _RulesPageState extends ConsumerState<RulesPage> {
  final _pattern = TextEditingController();
  String _category = kCategories.last;

  /// Set when a rule was saved with no name; typing clears it.
  bool _noPattern = false;

  @override
  void dispose() {
    _pattern.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final pattern = _pattern.text.trim();
    if (pattern.isEmpty) return setState(() => _noPattern = true);
    final ok = await runGuarded(
      context,
      () => ref.read(engineProvider).upsertRule(pattern, _category),
    );
    if (!ok || !mounted) return;
    _pattern.clear();
    ref.invalidate(rulesProvider);
  }

  /// Opens the category picker with [current] marked. Resolves with the pick,
  /// or null when dismissed.
  Future<String?> _pickCategory(String title, String current) =>
      showFincyBottomSheet<String>(
        context,
        title: title,
        builder: (sheet) {
          void pop(String pick) => Navigator.of(sheet).pop(pick);
          return OpenCategory(
            current: current,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CustomCategoryPills(current: current, onPick: pop),
                CategoryRows(current: current, onPick: pop),
              ],
            ),
          );
        },
      );

  /// The rule's sheet: a new category, or the way to forget the rule.
  Future<void> _edit(CategoryRule rule) async {
    final l10n = AppLocalizations.of(context);
    final picked = await showFincyBottomSheet<String>(
      context,
      title: l10n.rulesEditTitle(_ruleName(rule.pattern)),
      builder: (_) => _RuleEditSheet(rule: rule),
    );
    if (picked == null || picked == rule.pick || !mounted) return;
    if (picked == _removeRule) return _forget(rule);
    final ok = await runGuarded(
      context,
      () => ref.read(engineProvider).upsertRule(rule.pattern, picked),
    );
    if (ok && mounted) ref.invalidate(rulesProvider);
  }

  /// Asks before a rule goes.
  Future<void> _forget(CategoryRule rule) async {
    final l10n = AppLocalizations.of(context);
    final sure = await confirmDestructive(
      context,
      title: l10n.ruleForgetTitle,
      goes: l10n.ruleForgetGoes(_ruleName(rule.pattern)),
      stays: l10n.ruleForgetStays,
      permanent: false,
      confirmLabel: l10n.ruleForget,
      cancelLabel: l10n.ruleKeep,
    );
    if (!sure || !mounted) return;
    final ok = await runGuarded(
      context,
      () => ref.read(engineProvider).removeRule(rule.pattern),
    );
    if (ok && mounted) ref.invalidate(rulesProvider);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return asyncFrame(
      context,
      ref,
      title: l10n.rulesTitle,
      provider: rulesProvider,
      builder: (rules) {
        final fromYou = rules.where((r) => r.source == 'you').length;
        return ProfileFrame(
          title: l10n.rulesTitle,
          children: [
            CoverCard(
              pigment: Pigments.plain,
              child: Builder(
                builder: (context) {
                  final ink = context.fincyColors.text;
                  final soft = FincyType.s.copyWith(
                    color: context.fincyColors.soft,
                  );
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          l10n.rulesHead,
                          style: FincyType.body.copyWith(color: ink),
                        ),
                      ),
                      const SizedBox(height: Space.s48),
                      MediaQuery.withClampedTextScaling(
                        maxScaleFactor: FrameTokens.posterMaxScale,
                        child: Text(
                          l10n.rulesCount(rules.length),
                          style: FincyType.say48.copyWith(color: ink),
                        ),
                      ),
                      Text(l10n.rulesFromYou(fromYou), style: soft),
                      if (rules.length > fromYou)
                        Text(
                          l10n.rulesSharedCount(rules.length - fromYou),
                          style: soft,
                        ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: Space.s12),
            Text(
              l10n.rulesIntro,
              style: FincyType.p.copyWith(color: colors.soft),
            ),
            Reveal(
              child: rules.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: Space.s24),
                      child: Text(l10n.rulesEmpty, style: text.bodyMedium),
                    )
                  : null,
            ),
            // A rule that goes, or a search, closes up.
            MorphSize(
              child: ListSearch<CategoryRule>(
                items: rules,
                text: (r) => '${r.pattern} ${categoryLabel(l10n, r.pick)}',
                builder: (context, shown) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final pick in {for (final r in shown) r.pick}) ...[
                      const SizedBox(height: Space.s24),
                      Semantics(
                        header: true,
                        child: Text(
                          categoryLabel(l10n, pick),
                          style: FincyType.heading.copyWith(
                            color: context.fincyColors.category(pick).dye,
                          ),
                        ),
                      ),
                      const SizedBox(height: Space.s8),
                      Wrap(
                        spacing: Space.s8,
                        runSpacing: Space.s8,
                        children: [
                          for (final r in shown.where((r) => r.pick == pick))
                            _RuleChip(
                              rule: r,
                              onEdit: () => _edit(r),
                              onRemove: () => _forget(r),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: Space.s24),
            Semantics(
              header: true,
              child: Text(l10n.rulesAddTitle, style: text.titleMedium),
            ),
            const SizedBox(height: Space.s8),
            TextField(
              controller: _pattern,
              decoration: InputDecoration(
                labelText: l10n.rulesPatternLabel,
                errorText: _noPattern ? l10n.rulesPatternEmpty : null,
              ),
              onChanged: (_) {
                if (_noPattern) setState(() => _noPattern = false);
              },
            ),
            const SizedBox(height: Space.s12),
            ListRow(
              key: const ValueKey('rule-category'),
              icon: categoryIcon(_category),
              iconColor: categoryColor(context, _category),
              title: categoryLabel(l10n, _category),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                final picked = await _pickCategory(
                  l10n.splitsCategoryTitle,
                  _category,
                );
                if (picked != null && mounted) {
                  setState(() => _category = picked);
                }
              },
            ),
            const SizedBox(height: Space.s16),
            FincyButton(label: l10n.rulesAdd, onPressed: _add),
          ],
        );
      },
    );
  }
}

/// What [_RuleEditSheet] pops to forget the rule; no category is named so.
const _removeRule = '';

/// A rule's sheet: the sentence it will say, on the category's silk, above
/// every category. Pops the pick on Save, [_removeRule] on Remove.
class _RuleEditSheet extends ConsumerStatefulWidget {
  const _RuleEditSheet({required this.rule});

  final CategoryRule rule;

  @override
  ConsumerState<_RuleEditSheet> createState() => _RuleEditSheetState();
}

class _RuleEditSheetState extends ConsumerState<_RuleEditSheet> {
  late String _pick = widget.rule.pick;

  Future<void> _create() async {
    final made = await showCategoryEditor(context);
    // A category made here is what the rule was opened for: it is saved.
    if (made != null && mounted) Navigator.pop(context, made.id);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final category = splitPick(_pick).category;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CoverCard(
          pigment: Pigments.of(category),
          child: Builder(
            builder: (context) => Padding(
              padding: const EdgeInsets.only(top: Space.s48),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  l10n.rulePreview(
                    _ruleName(widget.rule.pattern),
                    categoryLabel(l10n, _pick),
                  ),
                  style: FincyType.say26.copyWith(
                    color: context.fincyColors.text,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: Space.s8),
        Text(
          widget.rule.source == 'you'
              ? l10n.rulesLearnedYou
              : l10n.rulesLearnedShared,
          style: FincyType.p.copyWith(color: colors.soft),
        ),
        const SizedBox(height: Space.s16),
        ListSearch<String>(
          items: ref.watch(categoryOrderProvider),
          text: (c) => categoryLabel(l10n, c),
          hint: l10n.categorySearchOnly,
          builder: (context, shown) => LayoutBuilder(
            builder: (context, box) {
              // Five to a row; fewer when large text needs the room.
              final large = MediaQuery.textScalerOf(context).scale(1) > 1;
              final columns = large
                  ? ProfileTokens.ruleColumnsLarge
                  : ProfileTokens.ruleColumns;
              return DrawerWrap(
                runSpacing: Space.s12,
                items: [
                  for (final c in shown)
                    (
                      item: SizedBox(
                        key: ValueKey('rule-item-$c'),
                        width: box.maxWidth / columns,
                        child: _CategoryTile(
                          key: ValueKey('rule-tile-$c'),
                          category: c,
                          selected: c == category,
                          onTap: () => setState(() => _pick = c),
                        ),
                      ),
                      drawer: c == category && subcategoriesOf(c).isNotEmpty
                          ? SubcategoryChips(
                              category: c,
                              current: _pick,
                              onPick: (p) => setState(() => _pick = p),
                              onAdd: () => addSubcategory(
                                context,
                                c,
                                (p) => setState(() => _pick = p),
                              ),
                            )
                          : null,
                    ),
                ],
              );
            },
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: FincyButton(
            key: const ValueKey('cat-new'),
            label: l10n.ruleNewCategory,
            icon: Icons.add_rounded,
            kind: FincyButtonKind.text,
            expand: false,
            onPressed: () => unawaited(_create()),
          ),
        ),
        const SizedBox(height: Space.s12),
        FincyButton(
          label: l10n.rulesAdd,
          onPressed: () => Navigator.pop(context, _pick),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _removeRule),
          child: Text(l10n.ruleRemove, style: TextStyle(color: colors.error)),
        ),
      ],
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    super.key,
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final String category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final label = categoryLabel(AppLocalizations.of(context), category);
    final color = categoryColor(context, category);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        child: Column(
          children: [
            Container(
              width: Space.minTarget,
              height: Space.minTarget,
              decoration: BoxDecoration(
                color: selected ? colors.text : colors.category(category).tint,
                borderRadius: BorderRadius.circular(Radii.card / 2),
              ),
              child: Icon(
                categoryIcon(category),
                color: selected ? colors.bg : color,
              ),
            ),
            const SizedBox(height: Space.s4),
            Text(
              label,
              maxLines: ProfileTokens.oneLine,
              overflow: TextOverflow.ellipsis,
              style: FincyType.s.copyWith(
                color: selected ? colors.text : colors.soft,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A rule's payee as shown: a name kept in lower case gets its capitals back,
/// a UPI ID stays as written. The stored pattern does not change.
String _ruleName(String pattern) => pattern.contains('@')
    ? pattern
    : [
        for (final word in pattern.split(' '))
          word.isEmpty ? word : word[0].toUpperCase() + word.substring(1),
      ].join(' ');

/// One rule as a chip in its category's tint. A tap opens its sheet, which
/// changes or removes it; a screen reader can remove it from the chip too.
class _RuleChip extends StatelessWidget {
  const _RuleChip({
    required this.rule,
    required this.onEdit,
    required this.onRemove,
  });

  final CategoryRule rule;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final name = _ruleName(rule.pattern);
    final learned = rule.source == 'you'
        ? l10n.rulesLearnedYou
        : l10n.rulesLearnedShared;
    // The list shows the pick; who taught it is read out here and in the sheet.
    return Semantics(
      container: true,
      button: true,
      label: '${l10n.rulesEditTooltip(name)}. $learned',
      excludeSemantics: true,
      onTap: onEdit,
      customSemanticsActions: {
        CustomSemanticsAction(label: l10n.rulesRemove(name)): onRemove,
      },
      child: ControlTap(
        key: ValueKey('rule-${rule.pattern}'),
        onTap: onEdit,
        radius: Radii.pill,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.category(rule.pick).tint,
            borderRadius: BorderRadius.circular(Radii.pill),
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              Space.s4,
              Space.s4,
              Space.s16,
              Space.s4,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Space.minTarget),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FincyAppTile.face(rule.pattern),
                  const SizedBox(width: Space.s8),
                  Flexible(
                    child: Text(
                      name,
                      style: FincyType.p.copyWith(color: colors.text),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _monthName(BuildContext context, int month) =>
    monthName(month, Localizations.localeOf(context).toString());

/// The last months' spending, and the days under the overall budget.
class YearPage extends ConsumerWidget {
  const YearPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // Premium (#66); an unconfirmed plan counts as Free, like Trends.
    if (!ref.watch(entitlementProvider).premium) {
      return ProfileFrame(
        title: l10n.yearTitle,
        children: [
          LockedCard(
            title: l10n.yearLockedTitle,
            benefit: l10n.yearLockedBenefit,
            onUnlock: () => context.push(Routes.paywall),
          ),
        ],
      );
    }
    return asyncFrame(
      context,
      ref,
      title: l10n.yearTitle,
      provider: ledgerProvider,
      builder: (entries) => asyncFrame(
        context,
        ref,
        title: l10n.yearTitle,
        provider: overallBudgetProvider,
        builder: (budget) {
          if (budget <= 0) {
            return ProfileFrame.state(
              title: l10n.yearTitle,
              state: EmptyState(
                icon: Icons.grid_view_outlined,
                title: l10n.yearEmptyTitle,
                message: l10n.yearEmptyMessage,
                actionLabel: l10n.yearEmptyAction,
                onAction: () => context.go(Routes.budgets),
              ),
            );
          }
          final data = yearData(entries, budget, ref.watch(nowProvider));
          return ProfileFrame(
            title: l10n.yearTitle,
            children: [_YearBody(data: data, entries: entries)],
          );
        },
      ),
    );
  }
}

/// The months as columns, the pressed one's story, and its calm days: days
/// under an even share of the overall budget.
class _YearBody extends StatefulWidget {
  const _YearBody({required this.data, required this.entries});

  final YearData data;
  final List<LedgerEntry> entries;

  @override
  State<_YearBody> createState() => _YearBodyState();
}

class _YearBodyState extends State<_YearBody> {
  int? _picked;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final data = widget.data;
    final months = data.months;
    bool tracked(MonthDays m) =>
        m.days.any((d) => d == DayState.under || d == DayState.over);
    final spent = [
      for (final m in months)
        widget.entries.fold(0, (sum, e) {
          final at = istNow(e.occurredAt);
          return e.ledgerClass == LedgerClass.spend &&
                  at.year == m.year &&
                  at.month == m.month
              ? sum + e.amount.value
              : sum;
        }),
    ];
    final seen = [
      for (final (i, m) in months.indexed)
        if (tracked(m)) i,
    ];
    // A usual month, and the lowest: of the finished months Fincy saw in full.
    final first = firstPaymentAt(widget.entries);
    int? usualOf(Iterable<int> of) => usualMonth([
      for (final i in of)
        (year: months[i].year, month: months[i].month, spend: spent[i]),
    ], first);
    final finished = [
      for (final i in seen)
        if (i < months.length - 1 && usualOf([i]) != null) i,
    ];
    final usual = usualOf(finished);
    final lowest = finished.isEmpty
        ? null
        : finished.reduce((a, b) => spent[b] < spent[a] ? b : a);
    var highest = months.length - 1;
    for (final i in seen) {
      if (spent[i] > spent[highest]) highest = i;
    }
    final at = _picked ?? highest;
    final month = months[at];
    int calm(MonthDays m) => m.days.where((d) => d == DayState.under).length;
    String name(MonthDays m) => _monthName(context, m.month);
    String initial(MonthDays m) => name(m).characters.first;
    final soft = FincyType.s.copyWith(color: colors.soft);
    final diff = usual == null ? 0 : spent[at] - usual;
    Widget fact(String label, String value, {VoidCallback? onTap}) => ListRow(
      title: label,
      trailing: Text(value, style: FincyType.body.copyWith(color: colors.text)),
      chevron: onTap != null,
      onTap: onTap,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.yearSpentIn(months.length), style: soft),
        const SizedBox(height: Space.s8),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: AmountText(
            Paise(spent.fold(0, (a, b) => a + b)),
            size: AmountSize.hero,
          ),
        ),
        const SizedBox(height: Space.s24),
        _asWide(
          months.length,
          SilkColumns(
            semanticsLabel: l10n.yearColumnsLabel,
            columns: [
              for (final (i, m) in months.indexed)
                SilkColumn(
                  label: initial(m),
                  value: spent[i],
                  amount: formatRupees(Paise(spent[i])),
                ),
            ],
            selected: at,
            onSelected: (i) => setState(() => _picked = i),
          ),
        ),
        const SizedBox(height: Space.s16),
        Semantics(
          liveRegion: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListRow(
                title: '${name(month)} ${month.year}',
                trailing: AmountText(Paise(spent[at]), size: AmountSize.large),
              ),
              Reveal(
                child: usual != null && diff != 0
                    ? Text(
                        diff > 0
                            ? l10n.yearAboveUsual(
                                formatRupees(Paise(diff)),
                                formatRupees(Paise(usual)),
                              )
                            : l10n.yearBelowUsual(
                                formatRupees(Paise(-diff)),
                                formatRupees(Paise(usual)),
                              ),
                        style: soft,
                      )
                    : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: Space.s24),
        SectionHeader(title: l10n.yearCalmDays),
        Text(
          l10n.yearUnder(data.underDays, data.trackedDays),
          style: FincyType.p.copyWith(color: colors.text),
        ),
        const SizedBox(height: Space.s12),
        _asWide(
          months.length,
          ExcludeSemantics(
            child: Row(
              children: [
                for (final (i, m) in months.indexed)
                  Expanded(
                    child: InkWell(
                      key: ValueKey('calm-$i'),
                      onTap: () => setState(() => _picked = i),
                      child: Column(
                        children: [
                          Container(
                            height: Space.minTarget,
                            alignment: Alignment.center,
                            margin: const EdgeInsets.all(Space.s4),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(Radii.small),
                              border: Border.all(
                                color: i == at ? colors.text : colors.line,
                              ),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                tracked(m) ? '${calm(m)}' : '',
                                style: FincyType.s.copyWith(color: colors.text),
                              ),
                            ),
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(initial(m), style: soft),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: Space.s8),
        Text(
          l10n.yearCalmMonth(name(month), calm(month), month.days.length),
          style: soft,
        ),
        const SizedBox(height: Space.s16),
        fact(
          l10n.yearBestMonthLabel,
          // No day under budget yet: no month is the best.
          data.bestMonthUnder == 0
              ? '–'
              : l10n.yearBestMonthValue(
                  _monthName(context, data.bestMonth),
                  data.bestMonthUnder,
                ),
          onTap: data.bestMonthUnder == 0
              ? null
              : () {
                  final best = months.firstWhere(
                    (m) => m.month == data.bestMonth,
                  );
                  context.push(Routes.calendarOf(best.year, best.month));
                },
        ),
        fact(
          l10n.yearLongestStreakLabel,
          l10n.yearStreakValue(data.longestStreak),
        ),
        if (lowest != null)
          fact(
            l10n.yearLowestLabel,
            '${name(months[lowest])} · ${formatRupees(Paise(spent[lowest]))}',
            onTap: () => context.push(
              Routes.calendarOf(months[lowest].year, months[lowest].month),
            ),
          ),
        const SizedBox(height: Space.s16),
        FincyButton(
          label: l10n.yearOpenTrends,
          kind: FincyButtonKind.secondary,
          onPressed: () => context.push(Routes.trends),
        ),
      ],
    );
  }
}

/// A year with few months keeps each month its own width, from the start.
Widget _asWide(int months, Widget child) => FractionallySizedBox(
  alignment: AlignmentDirectional.centerStart,
  widthFactor: months / yearMonths,
  child: child,
);

String milestoneTitle(AppLocalizations l10n, Milestone m) => switch (m) {
  Milestone.tracked30 => l10n.milestoneTracked30,
  Milestone.tracked90 => l10n.milestoneTracked90,
  Milestone.payments100 => l10n.milestonePayments100,
  Milestone.payments500 => l10n.milestonePayments500,
  Milestone.firstRule => l10n.milestoneFirstRule,
  Milestone.invite => l10n.milestoneInvite,
};

class MilestonesPage extends ConsumerWidget {
  const MilestonesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final wait = onDeviceWait(context, ref);
    if (wait != null) {
      return ProfileFrame.state(title: l10n.milestonesTitle, state: wait);
    }
    final rules = ref.watch(rulesProvider).value?.length ?? 0;
    final referral = ref.watch(referralProvider);
    final joined = referral.hasValue ? referral.requireValue.joined : null;
    final all = milestones(
      entries: ref.watch(ledgerProvider).requireValue,
      ruleCount: rules,
      joined: joined,
      now: ref.watch(nowProvider),
    );
    final done = all.where((m) => m.done).toList();
    final progress = all.where((m) => !m.done && m.started).toList();
    final todo = all.where((m) => !m.done && !m.started).toList();
    // The ledger keeps no date a milestone was reached on: the last of the
    // done ones, in the list's order, has the card.
    final latest = done.isEmpty ? null : done.last;
    // The next one is the nearest to done.
    final open = [...progress, ...todo];
    final next = open.isEmpty
        ? null
        : open.reduce(
            (a, b) => b.value / b.target > a.value / a.target ? b : a,
          );
    List<Widget> group(
      String title,
      List<MilestoneState> list,
      IconData icon,
    ) => [
      if (list.isNotEmpty) ...[
        const SizedBox(height: Space.s16),
        SectionHeader(title: title),
        for (final m in list)
          ListRow(
            icon: icon,
            title: milestoneTitle(l10n, m.milestone),
            titleMaxLines: InsightsTokens.titleLines,
            subtitle: m.done ? null : l10n.milestoneProgress(m.value, m.target),
          ),
      ],
    ];
    return ProfileFrame(
      title: l10n.milestonesTitle,
      children: [
        Text(
          l10n.milestonesDone(done.length, all.length),
          style: FincyType.say26.copyWith(color: colors.text),
        ),
        Text(
          l10n.milestonesLeft(progress.length, todo.length),
          style: FincyType.p.copyWith(color: colors.soft),
        ),
        const SizedBox(height: Space.s16),
        if (latest != null)
          CoverCard(
            pigment: Pigments.plain,
            child: Builder(
              builder: (context) {
                final ink = context.fincyColors.text;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.milestoneReached,
                      style: FincyType.body.copyWith(color: ink),
                    ),
                    const SizedBox(height: Space.s48),
                    MediaQuery.withClampedTextScaling(
                      maxScaleFactor: FrameTokens.posterMaxScale,
                      child: Text(
                        milestoneTitle(l10n, latest.milestone),
                        style: FincyType.say34.copyWith(color: ink),
                      ),
                    ),
                    if (latest.milestone == Milestone.firstRule) ...[
                      const SizedBox(height: Space.s16),
                      FincyButton(
                        label: l10n.milestoneSeeRules,
                        kind: FincyButtonKind.secondary,
                        expand: false,
                        onPressed: () => context.push(Routes.rules),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        if (next != null) ...[
          const SizedBox(height: Space.s24),
          SectionHeader(
            title: l10n.milestoneNext,
            total: l10n.milestoneToGo(next.target - next.value),
          ),
          Text(
            milestoneTitle(l10n, next.milestone),
            style: FincyType.body.copyWith(color: colors.text),
          ),
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: FrameTokens.posterMaxScale,
            child: Text(
              '${next.value}',
              style: FincyType.say34.copyWith(color: colors.text),
            ),
          ),
          Text(
            l10n.milestoneOfTarget(next.target),
            style: FincyType.s.copyWith(color: colors.soft),
          ),
          const SizedBox(height: Space.s8),
          ThreadMeter(value: next.value / next.target, color: colors.text),
        ],
        ...group(l10n.milestonesGroupDone, [
          for (final m in done)
            if (m != latest) m,
        ], Icons.check_circle_outline),
        ...group(l10n.milestonesGroupProgress, [
          for (final m in progress)
            if (m != next) m,
        ], Icons.timelapse),
        ...group(l10n.milestonesGroupTodo, [
          for (final m in todo)
            if (m != next) m,
        ], Icons.radio_button_unchecked),
      ],
    );
  }
}
