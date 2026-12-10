import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/auth/entitlement.dart';
import '../../app/categories.dart';
import '../../app/category_order.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/profile_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/list_row.dart';
import '../../widgets/locked_card.dart';
import '../../widgets/pill.dart';
import '../../widgets/states.dart';
import '../categories/category_editor.dart';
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

  @override
  void dispose() {
    _pattern.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final pattern = _pattern.text.trim();
    if (pattern.isEmpty) return;
    final ok = await runGuarded(
      context,
      () => ref.read(engineProvider).upsertRule(pattern, _category),
    );
    if (!ok) return;
    _pattern.clear();
    ref.invalidate(rulesProvider);
  }

  /// Asks for a new category and saves the rule under it.
  Future<void> _edit(CategoryRule rule) async {
    final l10n = AppLocalizations.of(context);
    final order = customFirst(ref.read(categoryOrderProvider));
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            Space.screen,
            Space.s8,
            Space.screen,
            Space.s16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  l10n.rulesEditTitle(rule.pattern),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const SizedBox(height: Space.s12),
              Wrap(
                spacing: Space.s8,
                runSpacing: Space.s8,
                children: [
                  for (final key in order)
                    ChoiceChip(
                      label: Text(categoryLabel(l10n, key)),
                      selected: key == rule.category,
                      onSelected: (_) => Navigator.of(context).pop(key),
                    ),
                  ActionChip(
                    key: const ValueKey('rule-edit-new-category'),
                    avatar: const Icon(Icons.add_rounded),
                    label: Text(l10n.categoryNew),
                    onPressed: () async {
                      final made = await showCategoryEditor(context);
                      if (made != null && context.mounted) {
                        Navigator.of(context).pop(made.id);
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || picked == rule.category || !mounted) return;
    final ok = await runGuarded(
      context,
      () => ref.read(engineProvider).upsertRule(rule.pattern, picked),
    );
    if (ok) ref.invalidate(rulesProvider);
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
            DotRingHero(
              total: ProfileTokens.ringDots,
              lit: rules.length.clamp(0, ProfileTokens.ringDots),
              value: '${rules.length}',
              caption: l10n.profileRulesRing,
            ),
            Semantics(
              header: true,
              child: Text(
                l10n.rulesHead,
                textAlign: TextAlign.center,
                style: text.headlineMedium,
              ),
            ),
            Text(
              l10n.rulesIntro,
              textAlign: TextAlign.center,
              style: text.bodyMedium!.copyWith(color: colors.text2),
            ),
            const SizedBox(height: Space.s12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: Space.s8,
              runSpacing: Space.s8,
              children: [
                FincyPill(label: l10n.rulesCount(rules.length)),
                FincyPill(label: l10n.rulesFromYou(fromYou)),
                FincyPill(label: l10n.rulesSharedCount(rules.length - fromYou)),
              ],
            ),
            const SizedBox(height: Space.s16),
            if (rules.isEmpty)
              FincyCard(
                padding: FincyCard.inset,
                child: Text(l10n.rulesEmpty, style: text.bodyMedium),
              )
            else
              for (final r in rules) ...[
                _RuleCard(
                  rule: r,
                  onEdit: () => _edit(r),
                  onRemove: () async {
                    final ok = await runGuarded(
                      context,
                      () => ref.read(engineProvider).removeRule(r.pattern),
                    );
                    if (ok) ref.invalidate(rulesProvider);
                  },
                ),
                const SizedBox(height: Space.s12),
              ],
            const SizedBox(height: Space.s24),
            Semantics(
              header: true,
              child: Text(l10n.rulesAddTitle, style: text.titleMedium),
            ),
            const SizedBox(height: Space.s8),
            TextField(
              controller: _pattern,
              decoration: InputDecoration(labelText: l10n.rulesPatternLabel),
            ),
            const SizedBox(height: Space.s12),
            Wrap(
              spacing: Space.s8,
              runSpacing: Space.s8,
              children: [
                for (final key in customFirst(ref.watch(categoryOrderProvider)))
                  ChoiceChip(
                    label: Text(
                      categoryLabel(AppLocalizations.of(context), key),
                    ),
                    selected: key == _category,
                    onSelected: (_) => setState(() => _category = key),
                  ),
                ActionChip(
                  key: const ValueKey('rule-new-category'),
                  avatar: const Icon(Icons.add_rounded),
                  label: Text(l10n.categoryNew),
                  onPressed: () async {
                    final made = await showCategoryEditor(context);
                    if (made != null && mounted) {
                      setState(() => _category = made.id);
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: Space.s16),
            FincyButton(label: l10n.rulesAdd, onPressed: _add),
          ],
        );
      },
    );
  }
}

/// One rule: the payee or UPI ID, its category, where it was learned from,
/// and the way to change or remove it (prototype `.ru-list`).
class _RuleCard extends StatelessWidget {
  const _RuleCard({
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
    final text = Theme.of(context).textTheme;
    final mine = rule.source == 'you';
    return FincyCard(
      padding: FincyCard.inset,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(rule.pattern, style: text.titleMedium),
                const SizedBox(height: Space.s8),
                FincyPill(label: categoryLabel(l10n, rule.category)),
                const SizedBox(height: Space.s8),
                Row(
                  children: [
                    ExcludeSemantics(
                      child: Icon(
                        mine ? Icons.person_outline : Icons.group_outlined,
                        size: Sizes.pillIcon,
                        color: colors.text3,
                      ),
                    ),
                    const SizedBox(width: Space.s8),
                    Flexible(
                      child: Text(
                        mine ? l10n.rulesLearnedYou : l10n.rulesLearnedShared,
                        style: text.bodySmall!.copyWith(color: colors.text3),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: Space.s8),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: l10n.rulesEditTooltip(rule.pattern),
                icon: const Icon(Icons.edit_outlined),
                onPressed: onEdit,
              ),
              Tooltip(
                message: l10n.rulesRemove(rule.pattern),
                child: TextButton(
                  onPressed: onRemove,
                  child: Text(
                    l10n.rulesRemoveLabel,
                    style: TextStyle(color: colors.error),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _monthName(BuildContext context, int month) =>
    monthName(month, Localizations.localeOf(context).toString());

/// Days under the overall budget over the last months, as a dot grid.
class YearPage extends ConsumerWidget {
  const YearPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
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
          Color colour(DayState s) => switch (s) {
            DayState.under => colors.accent,
            DayState.over => colors.text2,
            DayState.untracked || DayState.future => colors.dmOff,
          };
          return ProfileFrame(
            title: l10n.yearTitle,
            children: [
              DotRingHero(
                total: ProfileTokens.ringDots,
                lit: data.trackedDays == 0
                    ? 0
                    : (ProfileTokens.ringDots *
                              data.underDays /
                              data.trackedDays)
                          .ceil(),
                value: '${data.underDays}',
                caption: l10n.profileRingOf(data.trackedDays),
              ),
              Semantics(
                container: true,
                child: Text(
                  l10n.yearUnder(data.underDays, data.trackedDays),
                  textAlign: TextAlign.center,
                  style: text.headlineMedium,
                ),
              ),
              const SizedBox(height: Space.s16),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _StatTile(
                        label: l10n.yearBestMonthLabel,
                        value: l10n.yearBestMonthValue(
                          _monthName(context, data.bestMonth),
                          data.bestMonthUnder,
                        ),
                      ),
                    ),
                    const SizedBox(width: Space.s12),
                    Expanded(
                      child: _StatTile(
                        label: l10n.yearLongestStreakLabel,
                        value: l10n.yearStreakValue(data.longestStreak),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Space.s12),
              ExcludeSemantics(
                child: FincyCard(
                  padding: FincyCard.inset,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final m in data.months)
                        Column(
                          children: [
                            Text(
                              DateFormat.MMM(
                                Localizations.localeOf(context).toString(),
                              ).format(DateTime.utc(m.year, m.month)),
                              style: text.labelSmall,
                            ),
                            const SizedBox(height: Space.s4),
                            for (final d in m.days)
                              Padding(
                                padding: const EdgeInsets.only(
                                  bottom: Space.s4,
                                ),
                                child: SizedBox.square(
                                  dimension: ProfileTokens.yearDot,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: colour(d),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Space.s12),
              Text(
                l10n.yearLegend,
                style: text.bodySmall!.copyWith(color: colors.text3),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// A small caption over a bold value, in a glass tile (prototype `.yr-stat`).
class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: FincyCard(
        padding: FincyCard.inset,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: text.bodySmall!.copyWith(color: context.fincyColors.text3),
            ),
            const SizedBox(height: Space.s4),
            Text(value, style: text.titleMedium),
          ],
        ),
      ),
    );
  }
}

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
    final text = Theme.of(context).textTheme;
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
    Widget group(String title, List<MilestoneState> list, IconData icon) =>
        list.isEmpty
        ? const SizedBox.shrink()
        : RowGroup(
            title: title,
            rows: [
              for (final m in list)
                ListRow(
                  icon: icon,
                  title: milestoneTitle(l10n, m.milestone),
                  subtitle: m.done
                      ? null
                      : l10n.milestoneProgress(m.value, m.target),
                ),
            ],
          );
    return ProfileFrame(
      title: l10n.milestonesTitle,
      children: [
        DotRingHero(
          total: all.length,
          lit: done.length,
          value: '${done.length}',
          caption: l10n.profileRingOf(all.length),
        ),
        Text(
          l10n.milestonesDone(done.length, all.length),
          textAlign: TextAlign.center,
          style: text.headlineMedium,
        ),
        Text(
          l10n.milestonesLeft(progress.length, todo.length),
          textAlign: TextAlign.center,
          style: text.bodyMedium!.copyWith(color: colors.text2),
        ),
        group(l10n.milestonesGroupDone, done, Icons.check_circle_outline),
        group(l10n.milestonesGroupProgress, progress, Icons.timelapse),
        group(l10n.milestonesGroupTodo, todo, Icons.radio_button_unchecked),
      ],
    );
  }
}
