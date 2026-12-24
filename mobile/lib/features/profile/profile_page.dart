import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/frame_tokens.dart';
import '../../app/catch_up.dart';
import '../../app/refresh_actions.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/auth/entitlement.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/cover_card.dart';
import '../../widgets/fincy_icon_button.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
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

/// Profile: the member card (name, plan, how this month goes), a grid of
/// doors into the money pages, and the rows for everything else.
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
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
    return ProfileFrame(
      title: l10n.profileTitle,
      onRefresh: () => ref.read(catchUpProvider).pull(),
      onHardRefresh: () => hardRefreshWithNote(context, ref),
      action: FincyIconButton(
        icon: Icons.edit_outlined,
        label: l10n.profileEditAction,
        onPressed: () => context.push(Routes.profileEdit),
      ),
      children: [
        CoverCard(
          pigment: Pigments.plain,
          child: Builder(
            builder: (context) {
              final ink = context.fincyColors.text;
              final soft = context.fincyColors.soft;
              final small = FincyType.s.copyWith(color: soft);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      spacing: Space.s12,
                      runSpacing: Space.s4,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Text(
                          l10n.appName,
                          style: FincyType.body.copyWith(color: ink),
                        ),
                        if (!entitlement.unconfirmed)
                          Text(
                            entitlement.premium
                                ? l10n.planPremium
                                : l10n.planFree,
                            style: FincyType.body.copyWith(color: ink),
                          ),
                      ],
                    ),
                  ),
                  Reveal(
                    child: entitlement.unconfirmed
                        ? Text(
                            l10n.paywallUnconfirmed,
                            key: const ValueKey('profile-plan-unconfirmed'),
                            style: small,
                          )
                        : null,
                  ),
                  const SizedBox(height: Space.s48),
                  Reveal(
                    loading: profile.isLoading && !profile.hasValue,
                    child: user == null
                        ? null
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Semantics(
                                header: true,
                                child: MediaQuery.withClampedTextScaling(
                                  maxScaleFactor: FrameTokens.posterMaxScale,
                                  child: Text(
                                    user.name,
                                    style: FincyType.say34.copyWith(color: ink),
                                  ),
                                ),
                              ),
                              if (user.phone != null)
                                Text(displayPhone(user.phone!), style: small),
                            ],
                          ),
                  ),
                  Reveal(
                    child: !ready
                        ? null
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: Space.s12),
                              Divider(
                                height: 1,
                                color: context.fincyColors.line,
                              ),
                              const SizedBox(height: Space.s12),
                              Text(
                                moodLine(
                                  l10n,
                                  entries: entries,
                                  budget: budget,
                                  now: now,
                                  personality: personality,
                                ),
                                key: const ValueKey('profile-mood'),
                                style: FincyType.p.copyWith(color: ink),
                              ),
                              const SizedBox(height: Space.s8),
                              Text(
                                personalityLabel(l10n, personality),
                                style: small,
                              ),
                              Text(
                                l10n.profileCardStats(
                                  stats.months,
                                  stats.payments,
                                ),
                                style: small,
                              ),
                              if (percent != null)
                                Text(
                                  l10n.profileCardSaved(percent),
                                  style: small,
                                ),
                            ],
                          ),
                  ),
                ],
              );
            },
          ),
        ),
        Reveal(
          child: profile.hasError
              ? networkErrorStateFor(
                  profile.error!,
                  onRetry: () => ref.invalidate(profileProvider),
                  fallbackTitle: l10n.profileLoadErrorTitle,
                  fallbackMessage: l10n.profileLoadErrorMessage,
                )
              : null,
        ),
        const SizedBox(height: Space.s16),
        Reveal(child: wait),
        // The notes under the tiles arrive with the ledger.
        MorphSize(
          child: _Doors(
            doors: [
              (
                icon: Icons.account_balance_outlined,
                title: l10n.banksTitle,
                note: ready ? l10n.profileBanksNote(banks.length) : null,
                route: Routes.banks,
              ),
              (
                icon: Icons.flag_outlined,
                title: l10n.milestonesTitle,
                note: ready
                    ? l10n.milestonesDone(
                        marks.where((m) => m.done).length,
                        marks.length,
                      )
                    : null,
                route: Routes.milestones,
              ),
              (
                icon: Icons.repeat,
                title: l10n.profileRecurring,
                note: l10n.profileRecurringNote,
                route: Routes.recurring,
              ),
              (
                icon: Icons.tag,
                title: l10n.rulesTitle,
                note: l10n.rulesCount(rules),
                route: Routes.rules,
              ),
              (
                icon: Icons.link,
                title: l10n.profileLinked,
                note: l10n.profileLinkedNote,
                route: Routes.linked,
              ),
              (
                icon: Icons.group_add_outlined,
                title: l10n.inviteTitle,
                note: joined == null ? null : l10n.inviteJoined(joined),
                route: Routes.invite,
              ),
            ],
          ),
        ),
        RowGroup(
          rows: [
            navRow(
              context,
              icon: Icons.settings_outlined,
              title: l10n.settingsTitle,
              route: Routes.settings,
            ),
            navRow(
              context,
              icon: Icons.grid_view_outlined,
              title: l10n.yearTitle,
              route: Routes.year,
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

typedef _Door = ({IconData icon, String title, String? note, String route});

/// Two tiles a row; one a row at large text.
class _Doors extends StatelessWidget {
  const _Doors({required this.doors});

  final List<_Door> doors;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final one =
        MediaQuery.textScalerOf(context).scale(1) >= TextScaling.stackButtons;
    Widget tile(_Door d) => Semantics(
      button: true,
      child: Material(
        color: colors.raised,
        borderRadius: BorderRadius.circular(Radii.card),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(d.route),
          child: Padding(
            padding: const EdgeInsets.all(Space.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(child: Icon(d.icon, color: colors.text)),
                const SizedBox(height: Space.s24),
                Text(d.title, style: text.titleMedium),
                if (d.note != null)
                  Text(
                    d.note!,
                    style: text.bodySmall!.copyWith(color: colors.soft),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < doors.length; i += one ? 1 : 2)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.s8),
            child: one
                ? tile(doors[i])
                : IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: tile(doors[i])),
                        const SizedBox(width: Space.s8),
                        Expanded(
                          child: i + 1 < doors.length
                              ? tile(doors[i + 1])
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
          ),
      ],
    );
  }
}
