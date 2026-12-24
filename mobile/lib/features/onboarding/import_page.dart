import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart'
    show LedgerClass, LedgerEntry, Paise;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../../app/auth/auth_state.dart';
import '../../app/gmail/gmail_state.dart';
import '../../app/import_controller.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/format.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/first_run_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/first_run_scaffold.dart';
import '../../widgets/list_row.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/app_tile.dart';
import '../../widgets/fincy_wave.dart';
import '../../widgets/month_wave.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/section_header.dart';
import '../auth/auth_widgets.dart';
import '../banks/supported_banks_page.dart';
import '../profile/settings_pages.dart' show SettingsSections;
import 'onboarding_flow.dart';

/// Progress of the history import right after SMS access is granted. The
/// import belongs to the app-scoped controller, so leaving this page never
/// stops it.
///
/// With [step] the page is the last sign-up step: its button ends the first
/// run instead of going Home directly.
class ImportPage extends ConsumerStatefulWidget {
  const ImportPage({super.key, this.step});

  final OnboardingStep? step;

  @override
  ConsumerState<ImportPage> createState() => _ImportPageState();
}

class _ImportPageState extends ConsumerState<ImportPage> {
  /// A "Try again" is running (held for at least [FincyDurations.retryHold]
  /// so a quick failure still reads as a new attempt).
  bool _retrying = false;
  bool _tried = false;

  /// When the last retry failed again; null until it does.
  DateTime? _failedAt;

  Future<void> _retry() async {
    setState(() {
      _retrying = true;
      _tried = true;
      _failedAt = null;
    });
    unawaited(ref.read(importControllerProvider.notifier).start());
    await Future<void>.delayed(FincyDurations.retryHold);
    if (mounted) setState(() => _retrying = false);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(importControllerProvider, (_, next) {
      // A later read may have counted new senders.
      if (next is ImportDone) ref.invalidate(unreadSenderCountProvider);
      if (_tried && next is ImportFailed) {
        setState(() => _failedAt = DateTime.now());
      }
    });
    final l10n = AppLocalizations.of(context);
    final status = ref.watch(importControllerProvider);
    final step = widget.step;
    final failed = status is ImportFailed || _retrying;
    final denied = status is ImportPermissionMissing;
    final progress = switch (status) {
      ImportRunning(:final progress) ||
      ImportRescanning(:final progress) ||
      ImportDone(:final progress) => progress,
      _ => null,
    };
    // Watched from the start, so it is read by the time the import ends.
    final stored = ref.watch(ledgerProvider).value;
    final done = status is ImportDone;
    // A catch-up reports done from its start: only its last event says the read
    // is over.
    final nothing =
        done &&
        progress!.done &&
        progress.parsed == 0 &&
        (stored?.isEmpty ?? false);
    final unread = done ? ref.watch(unreadSenderCountProvider).value ?? 0 : 0;

    final failedAt = _failedAt;
    final running = !failed && !denied && !done;
    // The sign-up's own end; a later read from Settings says it finished first.
    final welcome = done && !nothing && step != null;
    final (title, subtitle) = failed
        ? (l10n.importFailedTitle, l10n.importFailedMessage)
        : denied
        ? (l10n.importPermissionTitle, l10n.importPermissionMessage)
        : nothing
        ? (l10n.importNoneTitle, l10n.importNoneBody)
        : welcome
        ? (l10n.importDoneHead, l10n.importDoneBody)
        : done
        ? (l10n.importTitleDone, l10n.importDoneHead)
        : status is ImportRescanning
        ? (l10n.importRescanTitle, l10n.importRescanBody)
        : (l10n.importTitleRunning, null);
    final hero = FirstRunHero(
      title: title,
      subtitle: subtitle,
      centered: failed,
    );

    final gmail = ref.watch(gmailStateProvider);
    void finish() => step == null
        ? context.go('/home')
        : unawaited(ref.read(onboardingFlowProvider).advance(step));

    return FirstRunScaffold(
      top: Reveal(child: welcome ? const SizedBox(height: Space.s48) : null),
      hero: Morph(
        child: KeyedSubtree(
          key: ValueKey(title),
          child: failed
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height:
                          MediaQuery.sizeOf(context).height *
                          FirstRunTokens.brokenDrop,
                    ),
                    const _BrokenLine(),
                    const SizedBox(height: Space.s32),
                    hero,
                  ],
                )
              : nothing
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [const _BigZero(), hero],
                )
              : hero,
        ),
      ),
      body: [
        // Each state of the read fades over the last one.
        Morph(
          child: KeyedSubtree(
            key: ValueKey(title),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (failed && failedAt != null)
                  KeyedSubtree(
                    key: ValueKey(failedAt),
                    child: AuthError(
                      l10n.importStillFailedAt(
                        l10n.importStillFailed,
                        MaterialLocalizations.of(
                          context,
                        ).formatTimeOfDay(TimeOfDay.fromDateTime(failedAt)),
                      ),
                    ),
                  ),
                if (!failed && denied) ...[
                  SectionHeader(title: l10n.importStillWorks),
                  for (final (icon, title, body) in [
                    (Icons.add, l10n.importWorksAdd, l10n.importWorksAddBody),
                    (
                      Icons.group_outlined,
                      l10n.importWorksSplit,
                      l10n.importWorksSplitBody,
                    ),
                    (
                      Icons.track_changes,
                      l10n.importWorksBudgets,
                      l10n.importWorksBudgetsBody,
                    ),
                  ])
                    ListRow(
                      icon: icon,
                      title: title,
                      subtitle: body,
                      titleMaxLines: null,
                    ),
                ],
                // The counts show from the first frame (at 0), so the screen does not
                // jump when the first one arrives.
                if (running) ...[
                  FincyWave(
                    height: FirstRunTokens.readingWaveHeight,
                    bars: FirstRunTokens.readingWaveBars,
                    animate: ref.watch(ambientMotionProvider),
                  ),
                  const SizedBox(height: Space.s24),
                  _Count(
                    progress?.scanned ?? 0,
                    l10n.importMessagesRead(progress?.scanned ?? 0),
                    style: FincyType.n74,
                    stacked: true,
                  ),
                  const SizedBox(height: Space.s16),
                  _Count(
                    progress?.parsed ?? 0,
                    l10n.importPaymentsFound(progress?.parsed ?? 0),
                  ),
                  _Count(progress?.duplicates ?? 0, l10n.importAlreadySaved),
                  const SizedBox(height: Space.s16),
                  FirstRunText(l10n.importHint),
                ],
                if (done && !nothing) ...[
                  const _MonthSoFar(),
                  _Count(
                    progress!.parsed,
                    l10n.importPaymentsFound(progress.parsed),
                    row: true,
                  ),
                  _Count(
                    progress.scanned,
                    l10n.importMessagesRead(progress.scanned),
                    row: true,
                  ),
                  _Count(
                    progress.duplicates,
                    l10n.importAlreadySaved,
                    row: true,
                  ),
                  ..._foundBanks(l10n),
                  if (unread > 0)
                    FincyButton(
                      label: l10n.importUnreadLine(unread),
                      kind: FincyButtonKind.text,
                      onPressed: () => unawaited(showBankRequest(context)),
                    ),
                ],
              ],
            ),
          ),
        ),
      ],
      actions: [
        // Each state of the read fades over the last one.
        Morph(
          child: KeyedSubtree(
            key: ValueKey(title),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.s8,
              children: [
                if (failed)
                  FincyButton(
                    label: _retrying ? l10n.importRetrying : l10n.importRetry,
                    busy: _retrying,
                    onPressed: () => unawaited(_retry()),
                  ),
                // What to do when the import found nothing.
                if (!failed && nothing) ...[
                  if (gmail is NotLinked)
                    FincyButton(
                      label: l10n.importNoneGmail,
                      onPressed: () => unawaited(
                        _open(Routes.settingsOf(SettingsSections.email)),
                      ),
                    ),
                  if (unread > 0)
                    FincyButton(
                      label: l10n.importNoneBank,
                      kind: FincyButtonKind.outline,
                      onPressed: () => unawaited(showBankRequest(context)),
                    ),
                  FincyButton(
                    label: l10n.importWorksAdd,
                    kind: FincyButtonKind.outline,
                    onPressed: () => unawaited(_open(Routes.add)),
                  ),
                ],
                // In the sign-up flow the SMS step is behind us; the redirect would
                // send this button straight back.
                if (!failed && denied && step == null)
                  FincyButton(
                    label: l10n.disclosureAllow,
                    kind: FincyButtonKind.secondary,
                    onPressed: () => context.go('/onboarding/sms'),
                  ),
                FincyButton(
                  label: l10n.importContinue,
                  kind: failed || nothing
                      ? FincyButtonKind.text
                      : FincyButtonKind.primary,
                  onPressed: finish,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Opens [location]. The sign-up redirect allows only the current step, so
  /// there the flow ends first (import is its last step), with Home under.
  Future<void> _open(String location) async {
    final router = GoRouter.of(context);
    final step = widget.step;
    if (step == null) {
      unawaited(router.push(location));
      return;
    }
    await ref.read(onboardingFlowProvider).advance(step);
    router.go(Routes.home);
    unawaited(router.push(location));
  }

  /// The banks whose messages the import found, ticked; none when the inbox
  /// read has no answer yet or fails.
  List<Widget> _foundBanks(AppLocalizations l10n) {
    final seen = ref.watch(seenBankIdsProvider).value ?? const <String>{};
    final found = [
      for (final b in ref.watch(engineProvider).supportedBanks)
        if (seen.contains(b.id)) b.name,
    ];
    return [
      if (found.isNotEmpty) ...[
        const SizedBox(height: Space.s16),
        SectionHeader(title: l10n.banksFoundOnPhone),
      ],
      for (final name in found)
        ListRow(
          leading: FincyAppTile.initial(name),
          title: name,
          titleMaxLines: null,
        ),
    ];
  }
}

/// A number and its words, read as one. [row] puts the words first and the
/// number at the end of a ruled line; [stacked] puts the words under it.
class _Count extends StatelessWidget {
  const _Count(
    this.value,
    this.label, {
    this.style,
    this.row = false,
    this.stacked = false,
  });

  final int value;
  final String label;
  final TextStyle? style;
  final bool row;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final big = (style ?? FincyType.say26).copyWith(color: colors.text);
    // Grouped the Indian way, like every other count.
    final shown = NumberFormat.decimalPattern('en_IN').format(value);
    // As a line of the list the words lead it.
    final said = row
        ? '${label.characters.first.toUpperCase()}'
              '${label.characters.skip(1)}'
        : label;
    final number = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        shown,
        style: row ? FincyType.amount.copyWith(color: colors.text) : big,
      ),
    );
    final words = Text(
      said,
      style: stacked || row ? FincyType.p.copyWith(color: colors.soft) : big,
    );
    return Semantics(
      container: true,
      label: '$value $label',
      excludeSemantics: true,
      child: row
          ? Container(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: colors.line)),
              ),
              padding: const EdgeInsets.symmetric(vertical: Space.s16),
              child: Row(
                children: [
                  Expanded(child: words),
                  const SizedBox(width: Space.s12),
                  Text(
                    shown,
                    style: FincyType.amount.copyWith(color: colors.text),
                  ),
                ],
              ),
            )
          : stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [number, words],
            )
          : Wrap(spacing: Space.s8, children: [number, words]),
    );
  }
}

/// This month's spend and its wave, from the ledger the import just filled.
/// Nothing until the totals are settled, so a half-counted figure never shows.
class _MonthSoFar extends ConsumerStatefulWidget {
  const _MonthSoFar();

  @override
  ConsumerState<_MonthSoFar> createState() => _MonthSoFarState();
}

class _MonthSoFarState extends ConsumerState<_MonthSoFar> {
  int? _picked;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final today = istNow(ref.watch(nowProvider));
    final month = istYearMonth(ref.watch(nowProvider));
    final summary = ref.watch(monthSummaryProvider(month)).value;
    if (summary == null || !summary.settled || summary.spend.value == 0) {
      return const SizedBox.shrink();
    }
    final spends = [
      for (final e in ref.watch(ledgerProvider).value ?? const <LedgerEntry>[])
        if (e.ledgerClass == LedgerClass.spend &&
            istYearMonth(e.occurredAt) == month)
          e,
    ];
    final name = monthName(
      month.month,
      Localizations.localeOf(context).toString(),
    );
    String date(int day) => '$day $name';
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.importSpentIn(name),
            style: FincyType.s.copyWith(color: context.fincyColors.soft),
          ),
          AmountText(
            summary.spend,
            size: AmountSize.hero,
            paise: true,
            alignment: AlignmentDirectional.centerStart,
          ),
          const SizedBox(height: Space.s8),
          MonthWave(
            days: DateUtils.getDaysInMonth(month.year, month.month),
            today: today.day,
            inset: 0,
            picked: _picked,
            onPicked: (day) => setState(() => _picked = day),
            payments: [
              for (final e in spends)
                WavePayment(
                  day: istNow(e.occurredAt).day,
                  paise: e.amount.value,
                  pigment: Pigments.of(e.category),
                ),
            ],
            semanticsLabel: l10n.homeWaveSpent(name),
            dayLabel: (day) => l10n.homeDayValue(
              date(day),
              formatRupees(
                Paise(
                  spends
                      .where((e) => istNow(e.occurredAt).day == day)
                      .fold(0, (sum, e) => sum + e.amount.value),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bars that stop and trail off into dots: the read that did not finish.
class _BrokenLine extends StatelessWidget {
  const _BrokenLine();

  @override
  Widget build(BuildContext context) {
    final faint = context.fincyColors.faint;
    return ExcludeSemantics(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          children: [
            const FincyWave(
              height: FirstRunTokens.readingWaveHeight,
              bars: FirstRunTokens.brokenBars,
              animate: false,
            ),
            for (var i = 0; i < FirstRunTokens.brokenDots; i++)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: Space.s4),
                child: SizedBox.square(
                  dimension: FirstRunTokens.brokenDot,
                  child: ColoredBox(color: faint),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The huge quiet zero of a read that found nothing.
class _BigZero extends StatelessWidget {
  const _BigZero();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        '0',
        style: FincyType.sized(FincyType.n74, FirstRunTokens.zero).copyWith(
          color: context.fincyColors.text.withValues(
            alpha: FirstRunTokens.zeroInk,
          ),
        ),
      ),
    ),
  );
}
