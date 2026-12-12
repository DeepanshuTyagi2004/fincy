import 'dart:math' as math;

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/catch_up.dart';
import '../../app/refresh_actions.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/auth/entitlement.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/profile_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/locked_card.dart';
import '../../widgets/orb.dart';
import '../../widgets/pill.dart';
import '../../widgets/rings.dart';
import '../../widgets/satellite.dart';
import '../../widgets/states.dart';
import 'ledger_insights.dart';
import 'profile_frame.dart';
import 'profile_providers.dart';
import 'profile_strips.dart';

String personalityLabel(AppLocalizations l10n, MoneyPersonality p) =>
    switch (p) {
      MoneyPersonality.gettingStarted => l10n.profilePersonalityStarting,
      MoneyPersonality.steadySaver => l10n.profilePersonalitySaver,
      MoneyPersonality.balanced => l10n.profilePersonalityBalanced,
      MoneyPersonality.tightMonth => l10n.profilePersonalityTight,
      MoneyPersonality.overspender => l10n.profilePersonalityOver,
    };

/// The Orbit profile: the user's orb inside rings with their banks, name,
/// plan and money personality, a few numbers, and the way to every page.
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final profile = ref.watch(profileProvider);
    // A failed reload keeps the old value: never show it (sign-out, next user).
    final user = profile.hasError ? null : profile.value;
    final wait = onDeviceWait(context, ref);
    final ready = wait == null;
    final entries = ref.watch(ledgerProvider).value ?? const <LedgerEntry>[];
    final now = ref.watch(nowProvider);
    final banks = bankAccounts(entries);
    final stats = trackedStats(entries);
    final percent = savingsPercent(entries, now);
    final personality = moneyPersonality(entries, now);
    final entitlement = ref.watch(entitlementProvider);
    final budget = ref.watch(overallBudgetProvider).value ?? 0;
    final rules = ref.watch(rulesProvider).value?.length ?? 0;
    final referral = ref.watch(referralProvider);
    final joined = referral.hasValue ? referral.requireValue.joined : null;
    final marks = milestones(
      entries: entries,
      ruleCount: rules,
      joined: joined,
      now: now,
    );
    final tiles = [
      (
        value: percent == null ? '–' : '$percent%',
        label: l10n.profileStatSavings,
      ),
      (value: '${stats.payments}', label: l10n.profileStatPayments),
      (value: '${stats.months}', label: l10n.profileStatMonths),
    ];
    return ProfileFrame(
      title: l10n.profileTitle,
      onRefresh: () => ref.read(catchUpProvider).pull(),
      onHardRefresh: () => hardRefreshWithNote(context, ref),
      action: IconButton(
        tooltip: l10n.profileEditAction,
        onPressed: () => context.push(Routes.profileEdit),
        icon: const Icon(Icons.edit_outlined),
      ),
      children: [
        Center(
          child: LayoutBuilder(
            builder: (context, box) => Rings(
              size: math.min(box.maxWidth, ProfileTokens.ringsSize),
              center: Orb(
                id: 'me',
                hue: user?.orbHue,
                size: ProfileTokens.orbSize,
                label: l10n.profileOrbLabel,
              ),
              satellites: [
                for (final (i, b) in banks.take(2).indexed)
                  RingSatellite(
                    angle: i == 0
                        ? ProfileTokens.outerAngle
                        : ProfileTokens.innerAngle,
                    ring: i == 0 ? null : 1,
                    child: Satellite(
                      leading: Icon(
                        Icons.account_balance_outlined,
                        size: Sizes.pillIcon,
                        color: colors.text,
                      ),
                      label: b.last4 == null
                          ? b.bank
                          : l10n.txnBankAccount(b.bank, b.last4!),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: Space.s16),
        if (user != null) ...[
          Semantics(
            header: true,
            child: Text(
              user.name,
              textAlign: TextAlign.center,
              style: text.headlineLarge,
            ),
          ),
          if (user.phone != null)
            Text(
              displayPhone(user.phone!),
              textAlign: TextAlign.center,
              style: text.bodyMedium!.copyWith(color: colors.text3),
            ),
        ] else if (profile.hasError)
          networkErrorStateFor(
            profile.error!,
            onRetry: () => ref.invalidate(profileProvider),
            fallbackTitle: l10n.profileLoadErrorTitle,
            fallbackMessage: l10n.profileLoadErrorMessage,
          ),
        const SizedBox(height: Space.s8),
        if (ready)
          Text(
            moodLine(
              l10n,
              entries: entries,
              budget: budget,
              now: now,
              personality: personality,
            ),
            key: const ValueKey('profile-mood'),
            textAlign: TextAlign.center,
            style: text.bodyLarge!.copyWith(color: colors.text2),
          ),
        const SizedBox(height: Space.s16),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: Space.s8,
          runSpacing: Space.s8,
          children: [
            if (!entitlement.unconfirmed)
              FincyPill(
                label: entitlement.premium ? l10n.planPremium : l10n.planFree,
                icon: entitlement.premium ? Icons.star_outline : null,
              ),
            if (ready) FincyPill(label: personalityLabel(l10n, personality)),
          ],
        ),
        if (entitlement.unconfirmed)
          Text(
            l10n.paywallUnconfirmed,
            key: const ValueKey('profile-plan-unconfirmed'),
            textAlign: TextAlign.center,
            style: text.bodySmall!.copyWith(color: colors.text3),
          ),
        const SizedBox(height: Space.s24),
        if (wait != null)
          wait
        else ...[
          LayoutBuilder(
            builder: (context, box) {
              final columns = (box.maxWidth / ProfileTokens.tileMinWidth)
                  .floor()
                  .clamp(1, ProfileTokens.tileMaxColumns);
              final width =
                  (box.maxWidth - Space.s12 * (columns - 1)) / columns;
              return Wrap(
                spacing: Space.s12,
                runSpacing: Space.s12,
                children: [
                  for (final t in tiles)
                    SizedBox(
                      width: width,
                      child: MergeSemantics(
                        child: FincyCard(
                          padding: FincyCard.inset,
                          child: Column(
                            children: [
                              Text(t.value, style: text.headlineMedium),
                              Text(
                                t.label,
                                textAlign: TextAlign.center,
                                style: text.bodySmall!.copyWith(
                                  color: colors.text3,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          if (budget > 0) ...[
            StripHead(title: l10n.profileYearHead, hint: l10n.profileYearHint),
            if (entitlement.premium)
              YearStrip(
                months: monthlySpend(entries, now),
                budget: budget,
                onTap: () => context.push(Routes.year),
              )
            else
              LockedCard(
                title: l10n.yearLockedTitle,
                benefit: l10n.yearLockedBenefit,
                onUnlock: () => context.push(Routes.paywall),
              ),
          ],
          StripHead(
            title: l10n.profileMilestonesHead,
            hint: l10n.profileMilestonesCount(
              marks.where((m) => m.done).length,
              marks.length,
            ),
          ),
          MilestoneStrip(
            states: marks,
            onTap: () => context.push(Routes.milestones),
          ),
        ],
        RowGroup(
          title: l10n.profileGroupYou,
          rows: [
            navRow(
              context,
              icon: Icons.grid_view_outlined,
              title: l10n.yearTitle,
              route: Routes.year,
            ),
            navRow(
              context,
              icon: Icons.flag_outlined,
              title: l10n.milestonesTitle,
              route: Routes.milestones,
            ),
            navRow(
              context,
              icon: Icons.group_add_outlined,
              title: l10n.inviteTitle,
              route: Routes.invite,
            ),
          ],
        ),
        RowGroup(
          title: l10n.profileGroupMoney,
          rows: [
            navRow(
              context,
              icon: Icons.account_balance_outlined,
              title: l10n.banksTitle,
              route: Routes.banks,
            ),
            navRow(
              context,
              icon: Icons.verified_outlined,
              title: l10n.banksSupportedRow,
              route: Routes.supportedBanks,
            ),
            navRow(
              context,
              icon: Icons.phone_android_outlined,
              title: l10n.upiTitle,
              route: Routes.upi,
            ),
            navRow(
              context,
              icon: Icons.repeat,
              title: l10n.profileRecurring,
              route: Routes.recurring,
            ),
            navRow(
              context,
              icon: Icons.tag,
              title: l10n.rulesTitle,
              route: Routes.rules,
            ),
          ],
        ),
        RowGroup(
          title: l10n.profileGroupApp,
          rows: [
            navRow(
              context,
              icon: Icons.settings_outlined,
              title: l10n.settingsTitle,
              route: Routes.settings,
            ),
            navRow(
              context,
              icon: Icons.language,
              title: l10n.languageTitle,
              route: Routes.language,
            ),
            navRow(
              context,
              icon: Icons.help_outline,
              title: l10n.helpTitle,
              route: Routes.help,
            ),
          ],
        ),
      ],
    );
  }
}
