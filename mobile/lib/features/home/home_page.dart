import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/async_keep.dart';
import '../../app/catch_up.dart';
import '../../app/refresh_actions.dart';
import '../../app/clock.dart';
import '../../app/format.dart';
import '../../app/import_controller.dart';
import '../../app/mask_amounts.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/ripple_tokens.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../dev/debug_menu.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/pill.dart';
import '../../widgets/fincy_refresh.dart';
import '../../widgets/entrance.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/reveal.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import '../auth/sign_in_controller.dart' show dataClearedNoticeProvider;
import '../alerts/notification_nudge.dart';
import '../balance/balance_checks_page.dart' show GapActions;
import '../balance/balance_gaps.dart';
import '../calendar/calendar_providers.dart';
import '../calendar/month_calendar_card.dart';
import '../insights/compare_periods.dart' show percentChange;
import '../insights/insights_providers.dart';
import '../splits/invites_card.dart' show incomingInvites;
import '../splits/pending_people.dart';
import '../splits/people_repository.dart' show invitesProvider;
import '../splits/splits_repository.dart';
import '../linked/link_suggestion_card.dart';
import '../linked/linked_providers.dart';
import '../sorting/just_paid_section.dart';
import '../today/today_providers.dart';
import '../today/today_section.dart';
import 'hero_card.dart';
import 'home_header.dart';
import 'home_backdrop.dart';
import 'recent_list.dart';
import 'ripple_pulse.dart';
import '../shell/fincy_snack.dart';
import '../splits/split_drawer.dart';
import '../splits/split_form.dart' show SplitNewArgs;

/// The Home tab: greeting, the month's total on the hero art, quick actions,
/// this week's spending and the recent transactions. Loading, empty, error
/// and permission-missing each get their own state.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  /// The hero shows received instead of spent.
  bool _received = false;

  /// Drives the hero art, which scrolls with the page.
  final _scroll = ScrollController();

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
  void dispose() {
    _scroll.dispose();
    super.dispose();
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

  Widget _body(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final inset = FincyContentInset.of(context);
    final ledger = ref.watch(ledgerProvider);
    // Keeps the midnight rollover of Today's deck alive while Home is.
    ref.watch(todayRolloverProvider);

    // Loading and error drop the hero art: there is no hero card to sit on
    // it, and the message must read on plain background. The error keeps the
    // greeting on top and its retry at the bottom, above the nav bar. (The
    // brief wait shows no greeting: the clock behind it would start ticking
    // before the ledger opens.)
    Widget wait(Widget child) => Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: child,
    );
    Widget failed(Widget child) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            left: Space.screen,
            top: Space.s16,
            right: Space.screen,
          ),
          child: HomeHeader(greeting: _greeting(context)),
        ),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: inset),
            child: child,
          ),
        ),
      ],
    );

    return ledger.whenKept(
      loading: () => wait(LoadingState(message: l10n.homeLoading)),
      error: (_, _) => failed(
        ErrorState(
          title: l10n.homeErrorTitle,
          message: l10n.homeErrorMessage,
          actionLabel: l10n.homeErrorRetry,
          onAction: () => ref.invalidate(ledgerProvider),
          pinAction: true,
        ),
      ),
      // The whole page, hero art included, slides with the pull (#124); the
      // status bar scrim stays fixed above it.
      data: (entries) => Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          FincyRefresh(
            onRefresh: () => ref.read(catchUpProvider).pull(),
            onHardRefresh: () => hardRefreshWithNote(context, ref),
            child: Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.none,
              children: [
                HomeBackdrop(scroll: _scroll),
                _content(context, entries, inset),
              ],
            ),
          ),
          const _StatusBarScrim(key: ValueKey('home-status-scrim')),
        ],
      ),
    );
  }

  String _greeting(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (greetingFor(
      ref.watch(clockProvider).value ?? ref.watch(nowProvider),
    )) {
      Greeting.morning => l10n.homeGreetingMorning,
      Greeting.afternoon => l10n.homeGreetingAfternoon,
      Greeting.evening => l10n.homeGreetingEvening,
    };
  }

  /// This month's calendar card, or the reading / loading / error state in a
  /// card of the same footprint. No empty days while the month is not known.
  Widget _calendar(BuildContext context, bool reading) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(nowProvider);
    final month = istYearMonth(now);
    final spend = ref.watch(monthSpendProvider(month));
    if (reading) return const _CalendarWait(child: ReadingState());
    return spend.whenKept(
      data: (days) => MonthCalendarCard(
        year: month.year,
        month: month.month,
        spend: days,
        now: now,
      ),
      loading: () =>
          _CalendarWait(child: LoadingState(message: l10n.homeLoading)),
      error: (_, _) => _CalendarWait(
        child: ErrorState(
          title: l10n.homeErrorTitle,
          message: l10n.homeErrorMessage,
          actionLabel: l10n.homeErrorRetry,
          onAction: () => ref.invalidate(ledgerProvider),
        ),
      ),
    );
  }

  /// The compact stand-in for the recent list while the ledger is empty, with
  /// the next useful step for where the user is.
  Widget _emptyRecent(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final status = ref.watch(importControllerProvider);
    final isIos = ref.watch(platformProvider) == TargetPlatform.iOS;
    Widget add() => FincyButton(
      key: const ValueKey('empty-add'),
      label: l10n.homeEmptyAdd,
      icon: Icons.add_rounded,
      kind: FincyButtonKind.secondary,
      onPressed: () => context.push(Routes.add),
    );
    if (isIos) {
      return _EmptyRecent(
        title: l10n.homeEmptyTitle,
        message: l10n.homeEmptyIos,
        action: add(),
      );
    }
    final granted = ref.watch(smsPermissionGrantedProvider);
    if (granted == null) {
      return _EmptyRecent(
        title: l10n.homeLoading,
        message: l10n.homeEmptyMessage,
        busy: true,
      );
    }
    if (!granted) {
      return _EmptyRecent(
        title: l10n.homePermissionTitle,
        message: l10n.homePermissionMessage,
        action: FincyButton(
          key: const ValueKey('empty-allow-sms'),
          label: l10n.homePermissionAction,
          // Never asks directly: the disclosure comes first.
          onPressed: () => context.push('/onboarding/sms'),
        ),
      );
    }
    if (status
        case ImportRunning(:final progress) ||
            ImportRescanning(:final progress)) {
      return _EmptyRecent(
        title: l10n.homeLoading,
        message: l10n.importProgress(progress.scanned, progress.parsed),
        busy: true,
      );
    }
    return _EmptyRecent(
      title: l10n.homeEmptyTitle,
      message: l10n.homeEmptyMessage,
      action: add(),
    );
  }

  Widget _content(
    BuildContext context,
    List<LedgerEntry> entries,
    double inset,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final now = ref.watch(nowProvider);
    final ist = istNow(now);
    final locale = Localizations.localeOf(context).toString();
    final month = monthName(ist.month, locale);

    final summaryState = ref.watch(monthSummaryProvider(istYearMonth(now)));
    final summary = summaryState.value;
    // A failed read shows a dash and a retry, never a made-up zero.
    final summaryFailed = summaryState.hasError && summary == null;
    // Month so far against the same days of last month, from the provider the
    // Insights Compare tile reads, so both show one figure (#121).
    final compare = ref.watch(compareProvider(monthSoFarQuery)).value;
    final gaps = ref.watch(balanceGapsProvider).value ?? const <BalanceGap>[];
    final lastMonth = monthShort(
      ist.month == DateTime.january ? DateTime.december : ist.month - 1,
      locale,
    );

    // During the first read every total counts rows at their raw class: show
    // "Reading your messages", never a number (#95). Later reads keep the
    // settled snapshot (#115).
    final reading =
        ref.watch(firstReadProvider) || (summary != null && !summary.settled);
    final totals = reading ? null : summary;
    final unsure = totals?.unsure ?? 0;

    // The IST days this month's counts cover, for the lists they open.
    final monthFirstDay = DateTime.utc(ist.year, ist.month);
    final monthLastDay = DateTime.utc(ist.year, ist.month + 1, 0);

    final String? pill;
    if (totals == null) {
      pill = null;
    } else if (_received) {
      pill = totals.needsReview > 0
          ? l10n.heroToReview(totals.needsReview)
          : null;
    } else if (compare == null || compare.comparison.b.spend.value == 0) {
      pill = null;
    } else {
      // b is above zero here, so the change is known.
      final percent = percentChange(
        compare.comparison.a.spend,
        compare.comparison.b.spend,
      )!;
      pill = percent == 0
          ? l10n.heroSame(lastMonth)
          : percent < 0
          ? l10n.heroLess(percent.abs(), lastMonth)
          : l10n.heroMore(percent, lastMonth);
    }

    final owedToYou =
        owedToYouTotal(
          shownSummary(ref.watch(balanceSummaryProvider(istYearMonth(now)))),
          ref.watch(pendingPeopleProvider).value,
        ) ??
        0;
    final invitesCount = incomingInvites(ref.watch(invitesProvider)).length;
    final greeting = _greeting(context);

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      controller: _scroll,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: Space.screen),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: Space.s16),
                Entrance(index: 0, child: HomeHeader(greeting: greeting)),
                Reveal(
                  child:
                      (entries.isNotEmpty &&
                          ref.watch(smsPermissionGrantedProvider) == false &&
                          ref.watch(platformProvider) == TargetPlatform.android)
                      ? _Notice(
                          child: _NoticeBanner(
                            icon: Icons.lock_outline,
                            message: l10n.importPermissionTitle,
                            actionLabel: l10n.homePermissionAction,
                            actionKey: const ValueKey(
                              'permission-banner-action',
                            ),
                            onAction: () => context.push('/onboarding/sms'),
                          ),
                        )
                      : null,
                ),
                // A failed catch-up: the numbers are real but may be behind.
                // Gone as soon as a run starts, so it never lingers.
                Reveal(
                  child: ref.watch(importControllerProvider) is ImportFailed
                      ? _Notice(
                          child: _NoticeBanner(
                            icon: Icons.sync_problem_outlined,
                            message: l10n.homeImportFailedTitle,
                            actionLabel: l10n.homeImportFailedAction,
                            actionKey: const ValueKey(
                              'import-failed-banner-action',
                            ),
                            onAction: () => ref
                                .read(importControllerProvider.notifier)
                                .start(),
                          ),
                        )
                      : null,
                ),
                // Alerts are on but Notification access is off (#160). Gone
                // for 7 days once dismissed.
                Reveal(
                  child: ref.watch(notificationNudgeProvider)
                      ? _Notice(
                          child: _NoticeBanner(
                            icon: Icons.notifications_active_outlined,
                            message: l10n.homeNotifNudgeMessage,
                            actionLabel: l10n.homeNotifNudgeAction,
                            actionKey: const ValueKey('notif-nudge-action'),
                            onAction: () =>
                                unawaited(openNotificationAccess(context, ref)),
                            dismissLabel: l10n.homeNotifNudgeDismiss,
                            dismissKey: const ValueKey('notif-nudge-dismiss'),
                            onDismiss: () => unawaited(
                              ref
                                  .read(notifNudgeDismissedProvider.notifier)
                                  .dismiss(),
                            ),
                          ),
                        )
                      : null,
                ),
                // Money moved between two balance messages with no row to
                // show for it: the newest open gap, with a link to the rest.
                Reveal(
                  child: gaps.isEmpty
                      ? null
                      : _Notice(
                          child: _NoticeBanner(
                            icon: Icons.account_balance_wallet_outlined,
                            message: balanceGapMessage(
                              l10n,
                              gaps.first,
                              masked: AmountMask.of(context),
                            ),
                            detail: balanceGapWindow(context, gaps.first),
                            actions: GapActions(
                              onAdd: () => addBalanceGap(context, gaps.first),
                              onNotNow: () =>
                                  unawaited(dismissBalanceGap(ref, gaps.first)),
                            ),
                            footer: gaps.length > 1
                                ? FincyButton(
                                    key: const ValueKey('balance-gap-more'),
                                    label: l10n.balanceGapMore(gaps.length - 1),
                                    kind: FincyButtonKind.text,
                                    onPressed: () =>
                                        context.push(Routes.balanceChecks),
                                  )
                                : null,
                          ),
                        ),
                ),
                const SizedBox(height: Space.s24),
                Entrance(
                  index: 1,
                  child: HeroCard(
                    amount: totals == null
                        ? null
                        : (_received ? totals.income : totals.spend),
                    reading: reading,
                    onRetry: summaryFailed && !reading
                        ? () => ref.invalidate(monthSummaryProvider)
                        : null,
                    label: _received
                        ? l10n.heroReceivedLabel(month)
                        : l10n.heroSpentLabel(month),
                    pill: pill,
                    note: unsure > 0 ? l10n.heroUnsure(unsure) : null,
                    onNote: () => context.push(
                      Routes.transactionsFiltered(
                        from: monthFirstDay,
                        to: monthLastDay,
                        unsureOnly: true,
                      ),
                    ),
                    onPill: _received
                        ? () => context.push(
                            Routes.transactionsFiltered(
                              from: monthFirstDay,
                              to: monthLastDay,
                              needsReviewOnly: true,
                            ),
                          )
                        : null,
                  ),
                ),
                // What friends owe you; hidden while loading or on error (#95).
                if (owedToYou > 0) ...[
                  const SizedBox(height: Space.s12),
                  Entrance(
                    index: 2,
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: FincyPill(
                        key: const ValueKey('owed-chip'),
                        icon: Icons.call_split_rounded,
                        label: l10n.homeOwedToYou(
                          formatRupees(Paise(owedToYou)),
                        ),
                        onTap: () => context.go(Routes.splits),
                      ),
                    ),
                  ),
                ],
                // Open split invites: one tap to the Splits tab to answer.
                if (invitesCount > 0) ...[
                  const SizedBox(height: Space.s12),
                  Entrance(
                    index: 2,
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: FincyPill(
                        key: const ValueKey('invites-banner'),
                        icon: Icons.mail_outline_rounded,
                        label: l10n.homeInvitesBanner(invitesCount),
                        onTap: () => context.go(Routes.splits),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: Space.s16),
                Entrance(
                  index: 2,
                  child: _Actions(
                    add: FincyButton(
                      label: l10n.homeAdd,
                      icon: Icons.add_rounded,
                      kind: FincyButtonKind.secondary,
                      onPressed: () => context.push(Routes.add),
                    ),
                    swapLabel: _received
                        ? l10n.heroSwapToSpent
                        : l10n.heroSwapToReceived,
                    onSwap: () => setState(() => _received = !_received),
                    split: FincyButton(
                      label: l10n.homeSplit,
                      icon: Icons.call_split_rounded,
                      kind: FincyButtonKind.secondary,
                      onPressed: () =>
                          showSplitDrawer(context, const SplitNewArgs()),
                    ),
                  ),
                ),
                const SizedBox(height: Space.s24),
                Entrance(
                  index: 3,
                  child: RipplePulse(
                    step: RippleStep.calendar,
                    builder: (context, lit) => AnimatedContainer(
                      duration: FincyDurations.m,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(Radii.card),
                        boxShadow: [
                          BoxShadow(
                            color: colors.accent.withValues(
                              alpha: lit ? RippleTokens.glowAlpha : 0,
                            ),
                            blurRadius: RippleTokens.glowBlur,
                          ),
                        ],
                      ),
                      child: _calendar(context, reading),
                    ),
                  ),
                ),
                Entrance(
                  index: 4,
                  // Each deck its own layer: one resizing or swiping never
                  // repaints the other.
                  child: const Column(
                    children: [
                      RepaintBoundary(
                        child: TodaySection(
                          padding: EdgeInsets.only(top: Space.s24),
                        ),
                      ),
                      RepaintBoundary(
                        child: JustPaidSection(
                          padding: EdgeInsets.only(top: Space.s24),
                        ),
                      ),
                    ],
                  ),
                ),
                // Its own layer, like the Entrance items: the decks above
                // resize it into place every frame without repainting it.
                const RepaintBoundary(
                  child: LinkSuggestionSection(
                    padding: EdgeInsets.only(top: Space.s24),
                  ),
                ),
                const SizedBox(height: Space.s24),
                Entrance(
                  index: 5,
                  // As tall with or without "See all", so the empty panel
                  // keeps the list's spacing under the title.
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: Space.minTarget,
                    ),
                    child: Center(
                      child: SectionHeader(
                        title: l10n.recentTitle,
                        actionLabel: entries.isEmpty ? null : l10n.homeSeeAll,
                        onAction: entries.isEmpty
                            ? null
                            : () => context.push(Routes.transactions),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: Space.screen),
          sliver: entries.isEmpty
              ? SliverToBoxAdapter(child: _emptyRecent(context))
              : RecentList(
                  entries: withoutClubbedMembers(
                    entries,
                  ).take(RecentList.count).toList(),
                  now: now,
                  linked: linkedCounts(entries),
                ),
        ),
        SliverToBoxAdapter(child: SizedBox(height: inset + Space.s16)),
      ],
    );
  }
}

/// A notice banner under the greeting, with the gap above it. It sits in a
/// [Reveal], so one coming or going (a dismissed nudge) opens or closes its
/// space on the size spring instead of moving the page at once.
class _Notice extends StatelessWidget {
  const _Notice({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Space.s16),
    child: child,
  );
}

/// A card the height of an empty state, holding a calendar-card stand-in.
class _CalendarWait extends StatelessWidget {
  const _CalendarWait({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => FincyCard(
    child: SizedBox(height: Sizes.emptyCardHeight, child: child),
  );
}

/// The top edge of the page body fades into the background, so the hero art
/// and anything scrolling past the status bar meet it without a hard line.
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

/// A compact panel where the recent list would be: icon (or a spinner while
/// busy), title, message and an optional next action. Under reduced motion the
/// spinner gives way to the inbox icon.
class _EmptyRecent extends StatelessWidget {
  const _EmptyRecent({
    required this.title,
    required this.message,
    this.action,
    this.busy = false,
  });

  final String title;
  final String message;
  final Widget? action;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final spin = busy && !MediaQuery.disableAnimationsOf(context);
    return Semantics(
      liveRegion: busy,
      child: FincyCard(
        radius: Radii.card,
        padding: FincyCard.inset,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: ExcludeSemantics(
                child: spin
                    ? SizedBox.square(
                        dimension: Space.s32,
                        child: CircularProgressIndicator(
                          strokeWidth: Sizes.spinnerStroke,
                          color: colors.accent,
                        ),
                      )
                    : Icon(
                        Icons.inbox_outlined,
                        size: Space.s32,
                        color: colors.text3,
                      ),
              ),
            ),
            const SizedBox(height: Space.s12),
            Text(title, textAlign: TextAlign.center, style: text.titleMedium),
            const SizedBox(height: Space.s8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: text.bodyMedium!.copyWith(color: colors.text2),
            ),
            if (action != null) ...[const SizedBox(height: Space.s16), action!],
          ],
        ),
      ),
    );
  }
}

/// Add, ⇅ and Split in a row; stacked, with the swap as a labelled button,
/// at large text sizes.
class _Actions extends StatelessWidget {
  const _Actions({
    required this.add,
    required this.swapLabel,
    required this.onSwap,
    required this.split,
  });

  final Widget add;
  final String swapLabel;
  final VoidCallback onSwap;
  final Widget split;

  @override
  Widget build(BuildContext context) {
    if (stackButtons(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          add,
          const SizedBox(height: Space.s12),
          FincyButton(
            key: const ValueKey('hero-swap'),
            label: swapLabel,
            icon: Icons.swap_vert_rounded,
            kind: FincyButtonKind.secondary,
            onPressed: onSwap,
          ),
          const SizedBox(height: Space.s12),
          split,
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: add),
        const SizedBox(width: Space.s12),
        _SwapButton(
          key: const ValueKey('hero-swap'),
          label: swapLabel,
          onPressed: onSwap,
        ),
        const SizedBox(width: Space.s12),
        Expanded(child: split),
      ],
    );
  }
}

/// The round ⇅ button between Add and Split.
class _SwapButton extends StatelessWidget {
  const _SwapButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: FincyCard(
        radius: Radii.pill,
        onTap: onPressed,
        child: SizedBox.square(
          dimension: Sizes.button,
          child: Icon(Icons.swap_vert_rounded, color: colors.text),
        ),
      ),
    );
  }
}

/// Shown above the hero when the ledger has data but new messages are not
/// arriving (SMS access off, or the last check failed): the numbers are real
/// but may be behind.
class _NoticeBanner extends StatelessWidget {
  const _NoticeBanner({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.actionKey,
    this.onAction,
    this.detail,
    this.actions,
    this.footer,
    this.dismissLabel,
    this.dismissKey,
    this.onDismiss,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final Key? actionKey;
  final VoidCallback? onAction;

  /// A smaller line under the message.
  final String? detail;

  /// Buttons that replace the one [actionLabel] button.
  final Widget? actions;

  /// A link under the buttons.
  final Widget? footer;

  /// A close button after the message, when the notice can be hidden.
  final String? dismissLabel;
  final Key? dismissKey;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return FincyCard(
      radius: Radii.card,
      padding: FincyCard.inset,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ExcludeSemantics(child: Icon(icon, color: colors.text3)),
              const SizedBox(width: Space.s12),
              Expanded(
                child: Text(
                  message,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              if (onDismiss != null)
                IconButton(
                  key: dismissKey,
                  tooltip: dismissLabel,
                  icon: const Icon(Icons.close),
                  color: colors.text3,
                  constraints: const BoxConstraints(
                    minWidth: Space.minTarget,
                    minHeight: Space.minTarget,
                  ),
                  onPressed: onDismiss,
                ),
            ],
          ),
          if (detail != null) ...[
            const SizedBox(height: Space.s4),
            Text(detail!, style: Theme.of(context).textTheme.bodySmall),
          ],
          const SizedBox(height: Space.s12),
          actions ??
              FincyButton(
                key: actionKey,
                label: actionLabel!,
                kind: FincyButtonKind.secondary,
                onPressed: onAction,
              ),
          ?footer,
        ],
      ),
    );
  }
}
