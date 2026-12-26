import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/async_keep.dart';
import '../../app/catch_up.dart';
import '../../app/format.dart';
import '../../app/import_controller.dart';
import '../../app/mask_amounts.dart';
import '../../app/providers.dart';
import '../../app/refresh_actions.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../dev/debug_menu.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/control_tap.dart';
import '../../widgets/fincy_banner.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_icon_button.dart';
import '../../widgets/fincy_refresh.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fincy_tabs.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/states.dart';
import '../alerts/notification_nudge.dart';
import '../auth/sign_in_controller.dart' show dataClearedNoticeProvider;
import '../calendar/calendar_providers.dart';
import '../calendar/day_sheet.dart';
import '../insights/compare_periods.dart' show percentChange;
import '../insights/insights_providers.dart';
import '../linked/linked_providers.dart';
import '../shell/fincy_snack.dart';
import '../splits/invites_card.dart' show incomingInvites;
import '../splits/pending_people.dart';
import '../splits/people_repository.dart' show invitesProvider;
import '../splits/splits_repository.dart';
import '../today/today_providers.dart';
import 'ask_stack.dart';
import 'hero_card.dart';
import 'home_header.dart';
import 'home_states.dart';
import 'home_wave.dart';
import 'recent_list.dart';

/// The Home tab: who it is, Spent or Received, the month's number over its
/// wave, the one stack of questions and the newest payments by day. Loading,
/// reading, empty, error and permission-missing each get their own state.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  /// The number and the wave show money received instead of spent.
  bool _received = false;

  /// The day picked on the wave, and the month it was picked in.
  ({YearMonth month, int day})? _picked;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showClearedNotice();
    });
  }

  /// A sign-in of a different account erased the last one's data: say so once.
  void _showClearedNotice() {
    if (!mounted || !ref.read(dataClearedNoticeProvider)) return;
    ref.read(dataClearedNoticeProvider.notifier).dismiss();
    showFincySnack(
      ScaffoldMessenger.of(context),
      AppLocalizations.of(context).signInDataCleared,
    );
  }

  @override
  Widget build(BuildContext context) {
    final page = _body(context);
    // Debug builds only: long-press Home for the debug menu. It covers the
    // whole page so it works in the empty, loading and error states too,
    // where a fresh debug install needs the menu most. The one place outside
    // `lib/dev/` that may reference it.
    if (kDebugMode) {
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onLongPress: () => showDebugMenu(context),
        child: page,
      );
    }
    return page;
  }

  String _month(BuildContext context, int month) =>
      monthName(month, Localizations.localeOf(context).toString());

  Widget _body(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final inset = FincyContentInset.of(context);
    final ledger = ref.watch(ledgerProvider);
    // Keeps the midnight rollover of today's payments alive while Home is.
    ref.watch(todayRolloverProvider);

    return Morph(
      fill: true,
      child: KeyedSubtree(
        // Loading, the error and Home itself fade over each other.
        key: ValueKey((ledger.hasValue, ledger.hasError && !ledger.hasValue)),
        child: ledger.whenKept(
          // No header while loading: its clock would start ticking before the
          // ledger opens.
          loading: () => Padding(
            padding: EdgeInsets.only(bottom: inset),
            child: LoadingState(message: l10n.homeLoading),
          ),
          error: (_, _) => CustomScrollView(
            slivers: [
              const SliverToBoxAdapter(child: HomeHeader()),
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: EdgeInsets.only(
                    left: Space.screen,
                    right: Space.screen,
                    bottom: inset + Space.s16,
                  ),
                  child: HomeFailed(
                    month: _month(
                      context,
                      istNow(ref.watch(nowProvider)).month,
                    ),
                    onRetry: () => ref.invalidate(ledgerProvider),
                  ),
                ),
              ),
            ],
          ),
          data: (entries) => Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.none,
            children: [
              FincyRefresh(
                onRefresh: () => ref.read(catchUpProvider).pull(),
                onHardRefresh: () => hardRefreshWithNote(context, ref),
                child: _content(context, entries, inset),
              ),
              const _StatusBarScrim(key: ValueKey('home-status-scrim')),
            ],
          ),
        ),
      ),
    );
  }

  /// The notices under the header: access lost, a failed catch-up, the alerts
  /// nudge, split invites and what friends owe.
  List<Widget> _notices(BuildContext context, List<LedgerEntry> entries) {
    final l10n = AppLocalizations.of(context);
    final month = istYearMonth(ref.watch(nowProvider));
    final balances = shownSummary(ref.watch(balanceSummaryProvider(month)));
    final pending = ref.watch(pendingPeopleProvider).value;
    final owed = owedToYouTotal(balances, pending) ?? 0;
    final owe = youOweTotal(balances, pending) ?? 0;
    String shown(int paise) =>
        AmountMask.of(context) ? maskedAmount : formatRupees(Paise(paise));
    final invites = incomingInvites(ref.watch(invitesProvider)).length;
    Widget? spaced(Widget? child) => child == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(
              left: Space.screen,
              right: Space.screen,
              top: Space.s12,
            ),
            child: child,
          );
    return [
      Reveal(
        child: spaced(
          entries.isNotEmpty &&
                  ref.watch(smsPermissionGrantedProvider) == false &&
                  ref.watch(platformProvider) == TargetPlatform.android
              ? FincyBanner(
                  key: const ValueKey('permission-banner'),
                  actionKey: const ValueKey('permission-banner-action'),
                  title: l10n.importPermissionTitle,
                  actionLabel: l10n.homePermissionAction,
                  onAction: () => context.push('/onboarding/sms'),
                )
              : null,
        ),
      ),
      // A failed catch-up: the numbers are real but may be behind. Gone as
      // soon as a run starts, so it never lingers.
      Reveal(
        child: spaced(
          ref.watch(importControllerProvider) is ImportFailed
              ? FincyBanner(
                  key: const ValueKey('import-failed-banner'),
                  actionKey: const ValueKey('import-failed-banner-action'),
                  title: l10n.homeImportFailedTitle,
                  actionLabel: l10n.homeImportFailedAction,
                  onAction: () =>
                      ref.read(importControllerProvider.notifier).start(),
                )
              : null,
        ),
      ),
      // Alerts are on but Notification access is off (#160). Gone for 7 days
      // once dismissed.
      Reveal(
        child: spaced(
          ref.watch(notificationNudgeProvider)
              ? FincyBanner(
                  key: const ValueKey('notif-nudge'),
                  actionKey: const ValueKey('notif-nudge-action'),
                  dismissKey: const ValueKey('notif-nudge-dismiss'),
                  title: l10n.homeNotifNudgeMessage,
                  actionLabel: l10n.homeNotifNudgeAction,
                  onAction: () =>
                      unawaited(openNotificationAccess(context, ref)),
                  dismissLabel: l10n.homeNotifNudgeDismiss,
                  onDismiss: () => unawaited(
                    ref.read(notifNudgeDismissedProvider.notifier).dismiss(),
                  ),
                )
              : null,
        ),
      ),
      Reveal(
        child: spaced(
          invites > 0
              ? FincyBanner(
                  key: const ValueKey('invites-banner'),
                  title: l10n.homeInvitesBanner(invites),
                  actionLabel: l10n.askSeeInvites,
                  onAction: () => context.go(Routes.splits),
                )
              : null,
        ),
      ),
      // What friends owe you and what you owe them (#260); hidden while
      // loading or on error (#95).
      Reveal(
        child: spaced(
          owed > 0 || owe > 0
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (owed > 0)
                      _BalanceRow(
                        key: const ValueKey('owed-chip'),
                        label: l10n.homeOwedLabel,
                        amount: shown(owed),
                        spoken: l10n.homeOwedToYou(shown(owed)),
                      ),
                    if (owe > 0)
                      _BalanceRow(
                        key: const ValueKey('owe-chip'),
                        label: l10n.splitsYouOweThem,
                        amount: shown(owe),
                        spoken: l10n.homeYouOwe(shown(owe)),
                        first: owed <= 0,
                      ),
                  ],
                )
              : null,
        ),
      ),
    ];
  }

  Widget _content(
    BuildContext context,
    List<LedgerEntry> entries,
    double inset,
  ) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(nowProvider);
    final month = istYearMonth(now);
    final shownMonth = _month(context, month.month);

    if (entries.isEmpty) {
      return CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          const SliverToBoxAdapter(child: HomeHeader()),
          SliverToBoxAdapter(
            child: Column(children: _notices(context, entries)),
          ),
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: EdgeInsets.only(
                left: Space.screen,
                right: Space.screen,
                bottom: inset + Space.s16,
              ),
              child: _empty(context, shownMonth),
            ),
          ),
        ],
      );
    }

    final summaryState = ref.watch(monthSummaryProvider(month));
    final summary = summaryState.value;
    // A failed read shows a dash and a retry, never a made-up zero.
    final failed = summaryState.hasError && summary == null;
    // During the first read every total counts rows at their raw class: show
    // "Reading your messages", never a number (#95). Later reads keep the
    // settled snapshot (#115).
    final reading =
        ref.watch(firstReadProvider) || (summary != null && !summary.settled);
    final spend = reading ? null : ref.watch(monthSpendProvider(month));
    final status = ref.watch(importControllerProvider);
    final daily = spend?.value;

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        const SliverToBoxAdapter(child: HomeHeader()),
        SliverToBoxAdapter(child: Column(children: _notices(context, entries))),
        // "Reading your messages" gives way to the month's number, and the
        // number's height follows a tab or a picked day.
        SliverToBoxAdapter(
          child: Morph(
            child: KeyedSubtree(
              key: ValueKey(reading),
              child: reading
                  ? Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Space.screen,
                      ),
                      child: HomeReading(
                        month: shownMonth,
                        read: switch (status) {
                          ImportRunning(:final progress) ||
                          ImportRescanning(:final progress) => progress.scanned,
                          _ => null,
                        },
                      ),
                    )
                  : _total(
                      context,
                      entries,
                      summary: summary,
                      failed: failed,
                      spend: daily,
                      spendFailed:
                          spend != null && spend.hasError && daily == null,
                      month: month,
                      today: istNow(now).day,
                      monthLabel: shownMonth,
                    ),
            ),
          ),
        ),
        const SliverToBoxAdapter(
          child: RepaintBoundary(
            child: HomeAskStack(
              padding: EdgeInsets.only(
                left: Space.s12,
                top: Space.s16,
                right: Space.s12,
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: Space.screen),
          sliver: RecentList(
            entries: withoutClubbedMembers(entries).toList(),
            now: now,
            linked: linkedCounts(entries),
            // Early in a month the list reaches into earlier ones.
            daySpend: {
              for (final m in {
                for (final day in RecentList.days(
                  withoutClubbedMembers(entries).toList(),
                ).keys)
                  (year: day.year, month: day.month),
              })
                for (final MapEntry(key: day, value: paise)
                    in ref.watch(monthSpendProvider(m)).value?.entries ??
                        const <MapEntry<int, Paise>>[])
                  DateTime.utc(m.year, m.month, day): paise,
            },
            onReview:
                (ref.watch(todayPaymentsProvider).value ?? const []).isEmpty
                ? null
                : () => context.push(Routes.today),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            Space.screen,
            Space.s24,
            Space.screen,
            inset + Space.s16,
          ),
          sliver: SliverToBoxAdapter(
            child: FincyButton(
              key: const ValueKey('home-see-all'),
              label: l10n.homeAllPayments,
              kind: FincyButtonKind.secondary,
              onPressed: () => context.push(Routes.transactions),
            ),
          ),
        ),
      ],
    );
  }

  /// The Spent and Received words, the calendar, the number, the line of words
  /// under it and the wave.
  Widget _total(
    BuildContext context,
    List<LedgerEntry> entries, {
    required MonthSummary? summary,
    required bool failed,
    required Map<int, Paise>? spend,
    required bool spendFailed,
    required YearMonth month,
    required int today,
    required String monthLabel,
  }) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final payments = wavePayments(entries, month, received: _received);
    // A pick from another month is gone.
    final day = _picked?.month == month ? _picked!.day : null;
    Paise dayAmount(int d) => _received
        ? Paise(
            payments
                .where((e) => istNow(e.occurredAt).day == d)
                .fold(0, (sum, e) => sum + e.amount.value),
          )
        : spend?[d] ?? const Paise(0);
    final total = summary == null
        ? null
        : day != null
        ? (!_received && spend == null ? null : dayAmount(day))
        : _received
        ? summary.income
        : summary.spend;
    final date = day == null ? null : '$day $monthLabel';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(
            start: Space.screen,
            end: Space.s8,
            top: Space.s8,
          ),
          child: Row(
            children: [
              Expanded(
                child: FincyTabs(
                  keyPrefix: 'home-tab',
                  labels: [l10n.homeTabSpent, l10n.homeTabReceived],
                  selected: _received ? 1 : 0,
                  onChanged: (i) => setState(() => _received = i == 1),
                ),
              ),
              FincyIconButton(
                key: const ValueKey('home-calendar'),
                icon: Icons.calendar_today_outlined,
                label: l10n.insightsOpenCalendar,
                onPressed: () =>
                    context.push(Routes.calendarOf(month.year, month.month)),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.screen),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HeroCard(
                amount: total,
                label:
                    date ??
                    (_received
                        ? l10n.heroReceivedLabel(monthLabel)
                        : l10n.heroSpentLabel(monthLabel)),
                onRetry: failed || (day != null && spendFailed && !_received)
                    ? () => ref
                        ..invalidate(monthSummaryProvider)
                        ..invalidate(monthSpendProvider)
                    : null,
              ),
              Morph(
                child: SizedBox(
                  key: ValueKey(day != null),
                  width: double.infinity,
                  child: day != null
                      ? Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: Space.s12,
                          children: [
                            _Words(
                              key: const ValueKey('home-day-open'),
                              text: l10n.homeDayPayments(
                                payments
                                    .where(
                                      (e) => istNow(e.occurredAt).day == day,
                                    )
                                    .length,
                                '${weekdayName(DateTime.utc(month.year, month.month, day).weekday, locale)} $date',
                              ),
                              onTap: () => unawaited(
                                showDaySheet(
                                  context,
                                  month: month,
                                  day: day,
                                  today: today,
                                  received: _received,
                                ),
                              ),
                            ),
                            _Words(
                              key: const ValueKey('home-whole-month'),
                              text: l10n.homeWholeMonth,
                              onTap: () => setState(() => _picked = null),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (summary != null)
                              ..._lines(context, summary, month, locale),
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: Space.s8),
        HomeWave(
          month: month,
          today: today,
          payments: payments,
          picked: day,
          received: _received,
          dayAmount: dayAmount,
          onPicked: (d) => setState(() => _picked = (month: month, day: d)),
        ),
      ],
    );
  }

  /// The comparison (or what is left to review), then what is unsure.
  List<Widget> _lines(
    BuildContext context,
    MonthSummary summary,
    YearMonth month,
    String locale,
  ) {
    final l10n = AppLocalizations.of(context);
    // The IST days this month's counts cover, for the lists they open.
    final first = DateTime.utc(month.year, month.month);
    final last = DateTime.utc(month.year, month.month + 1, 0);
    String? line;
    if (_received) {
      if (summary.needsReview > 0) {
        line = l10n.heroToReview(summary.needsReview);
      }
    } else {
      // Month so far against the same days of last month, from the provider
      // the Insights Compare tile reads, so both show one figure (#121).
      final compare = ref.watch(compareProvider(monthSoFarQuery)).value;
      if (compare != null && compare.comparison.b.spend.value != 0) {
        // b is above zero here, so the change is known.
        final percent = percentChange(
          compare.comparison.a.spend,
          compare.comparison.b.spend,
        )!;
        final lastMonth = monthShort(
          month.month == DateTime.january ? DateTime.december : month.month - 1,
          locale,
        );
        line = percent == 0
            ? l10n.heroSame(lastMonth)
            : percent < 0
            ? l10n.heroLess(percent.abs(), lastMonth)
            : l10n.heroMore(percent, lastMonth);
      }
    }
    return [
      if (line != null)
        _Words(
          key: const ValueKey('hero-line'),
          text: line,
          onTap: _received
              ? () => context.push(
                  Routes.transactionsFiltered(
                    from: first,
                    to: last,
                    needsReviewOnly: true,
                  ),
                )
              : null,
        ),
      if (summary.unsure > 0)
        _Words(
          key: const ValueKey('hero-note'),
          text: l10n.heroUnsure(summary.unsure),
          onTap: () => context.push(
            Routes.transactionsFiltered(
              from: first,
              to: last,
              unsureOnly: true,
            ),
          ),
        ),
    ];
  }

  /// The poster while the ledger is empty, with the next useful step.
  Widget _empty(BuildContext context, String month) {
    final l10n = AppLocalizations.of(context);
    final status = ref.watch(importControllerProvider);
    final isIos = ref.watch(platformProvider) == TargetPlatform.iOS;
    Widget add(String label, {bool quiet = false}) => FincyButton(
      key: const ValueKey('empty-add'),
      label: label,
      kind: quiet ? FincyButtonKind.secondary : FincyButtonKind.primary,
      onPressed: () => context.push(Routes.add),
    );
    Widget statement() => FincyButton(
      key: const ValueKey('empty-import'),
      label: l10n.homeImportStatement,
      kind: FincyButtonKind.secondary,
      onPressed: () => context.push(Routes.statementImport),
    );
    HomeEmpty nothing(String message) => HomeEmpty(
      month: month,
      title: l10n.homeEmptyTitle,
      message: message,
      actions: [add(l10n.homeEmptyAdd), statement()],
    );
    if (isIos) return nothing(l10n.homeEmptyIos);
    final granted = ref.watch(smsPermissionGrantedProvider);
    if (granted == null) {
      return HomeEmpty(
        month: month,
        title: l10n.homeLoading,
        message: l10n.homeEmptyMessage,
        busy: true,
      );
    }
    if (!granted) {
      return HomeEmpty(
        month: month,
        title: l10n.homePermissionTitle,
        message: l10n.homePermissionMessage,
        actions: [
          FincyButton(
            key: const ValueKey('empty-allow-sms'),
            label: l10n.homePermissionAction,
            // Never asks directly: the disclosure comes first.
            onPressed: () => context.push('/onboarding/sms'),
          ),
          add(l10n.homeAddByHand, quiet: true),
        ],
      );
    }
    if (status
        case ImportRunning(:final progress) ||
            ImportRescanning(:final progress)) {
      return HomeEmpty(
        month: month,
        title: l10n.homeLoading,
        message: l10n.importProgress(progress.scanned, progress.parsed),
        busy: true,
      );
    }
    return nothing(l10n.homeEmptyMessage);
  }
}

/// A line of words under the number; tappable ones are underlined.
class _Words extends StatelessWidget {
  const _Words({super.key, required this.text, this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final words = Text(
      text,
      style: FincyType.p.copyWith(
        color: colors.soft,
        decoration: onTap == null ? null : TextDecoration.underline,
        decorationColor: colors.faint,
      ),
    );
    if (onTap == null) return words;
    return Semantics(
      button: true,
      child: ControlTap(
        onTap: onTap!,
        radius: Radii.small,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Space.minTarget),
          child: Align(
            widthFactor: 1,
            heightFactor: 1,
            alignment: AlignmentDirectional.centerStart,
            child: words,
          ),
        ),
      ),
    );
  }
}

/// "Owed to you" or "You owe" between two hairlines; opens the splits
/// overview.
class _BalanceRow extends StatelessWidget {
  const _BalanceRow({
    super.key,
    required this.label,
    required this.amount,
    required this.spoken,
    this.first = true,
  });

  final String label;
  final String amount;
  final String spoken;

  /// Draws the line above too; a row under another has that one's.
  final bool first;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final rule = BorderSide(color: colors.line);
    return Semantics(
      button: true,
      label: spoken,
      excludeSemantics: true,
      onTap: () => context.push(Routes.splitsOverview),
      child: ControlTap(
        radius: Radii.small,
        onTap: () => context.push(Routes.splitsOverview),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: first ? rule : BorderSide.none, bottom: rule),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Space.s48 + Space.s16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: FincyType.body.copyWith(color: colors.text),
                  ),
                ),
                const SizedBox(width: Space.s12),
                Text(
                  amount,
                  style: FincyType.amount.copyWith(color: colors.text),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The top edge of the page fades into the background, so anything scrolling
/// past the status bar meets it without a hard line.
class _StatusBarScrim extends StatelessWidget {
  const _StatusBarScrim({super.key});

  @override
  Widget build(BuildContext context) {
    final bg = context.fincyColors.bg;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: Space.s16,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [bg, bg.withValues(alpha: 0)],
            ),
          ),
        ),
      ),
    );
  }
}
