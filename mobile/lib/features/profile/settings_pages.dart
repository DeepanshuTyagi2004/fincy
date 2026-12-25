import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../onboarding/alert_sample.dart';
import '../../app/auth/entitlement.dart';
import '../../app/fincy_config.dart';
import '../../app/gmail/gmail_state.dart';
import '../../app/import_controller.dart';
import '../../app/mask_amounts.dart';
import '../../app/notification_ingest.dart';
import '../../app/premium/purchase_controller.dart';
import '../alerts/alerts_providers.dart';
import '../alerts/notification_nudge.dart';
import '../alerts/payment_alerts.dart';
import '../alerts/receive_sms.dart';
import '../onboarding/notification_permission.dart';
import '../shell/fincy_nav_bar.dart' show tabLabels;
import '../shell/fincy_snack.dart';
import '../../app/routes.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../budgets/budget_data.dart' show budgetViewsProvider;
import '../premium/plan_facts.dart';
import '../splits/pending_people.dart';
import '../splits/splits_models.dart';
import '../splits/splits_repository.dart';
import '../transactions/transaction_filter.dart' show freeHistoryMonths;
import '../../app/scan_to_pay.dart';
import '../../app/tab_order.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/profile_tokens.dart';
import '../../app/theme/frame_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/cover_card.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/fincy_banner.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/list_row.dart';
import '../../widgets/list_search.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/states.dart';
import '../splits/url_opener.dart';
import 'categories_section.dart';
import 'email_section.dart';
import 'profile_frame.dart';
import 'settings_extra_pages.dart';
import 'tab_order_page.dart';
import 'profile_providers.dart';

/// The sections of `/settings/:section`.
abstract final class SettingsSections {
  static const notifications = 'notifications';
  static const privacy = 'privacy';
  static const tabOrder = 'tab-order';
  static const categories = 'categories';
  static const plan = 'plan';
  static const statementImport = 'import';
  static const export = 'export';
  static const email = 'email';
  static const scan = 'scan';
  static const paymentNotifications = 'payment-notifications';
  static const deleteAccount = 'delete';
  static const appearance = 'appearance';
  static const alerts = 'alerts';
  static const security = 'security';
  static const about = 'about';
}

String _themeLabel(AppLocalizations l10n, ThemeChoice c) => switch (c) {
  ThemeChoice.system => l10n.themeSystem,
  ThemeChoice.dark => l10n.themeDark,
  ThemeChoice.light => l10n.themeLight,
  ThemeChoice.auto => l10n.themeAuto,
};

/// One row of Settings and the words a search finds it by.
typedef _Setting = ({String text, Widget row});

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final lock = ref.watch(appLockSettingsProvider);
    final entitlement = ref.watch(entitlementProvider);
    final labels = tabLabels(l10n);
    final android = ref.watch(platformProvider) == TargetPlatform.android;
    final version = ref.watch(appVersionProvider);
    final gmail = ref.watch(gmailStateProvider);
    _Setting row(String title, String? sub, Widget child) =>
        (text: '$title ${sub ?? ''}', row: child);
    _Setting link(IconData icon, String title, String? sub, String route) =>
        row(
          title,
          sub,
          navRow(
            context,
            icon: icon,
            title: title,
            subtitle: sub,
            route: route,
          ),
        );
    _Setting nav(IconData icon, String title, String? sub, String section) =>
        link(icon, title, sub, Routes.settingsOf(section));
    final planName = entitlement.unconfirmed
        ? l10n.paywallUnconfirmed
        : entitlement.premium
        ? l10n.planPremium
        : l10n.planFree;
    final groups = <({String title, List<_Setting> rows})>[
      (
        title: l10n.settingsLook,
        rows: [
          nav(
            Icons.palette_outlined,
            l10n.settingsAppearance,
            _themeLabel(l10n, ref.watch(themeChoiceProvider)),
            SettingsSections.appearance,
          ),
          nav(
            Icons.swap_vert_rounded,
            l10n.settingsTabOrder,
            [for (final t in ref.watch(tabOrderProvider)) labels[t]].join(', '),
            SettingsSections.tabOrder,
          ),
        ],
      ),
      (
        title: l10n.settingsAlertsAndSafety,
        rows: [
          nav(
            Icons.chat_bubble_outline,
            l10n.settingsPaymentAlerts,
            l10n.settingsAlertsRowSub,
            SettingsSections.alerts,
          ),
          nav(
            Icons.notifications_outlined,
            l10n.settingsNotifications,
            l10n.settingsNotificationsSub,
            SettingsSections.notifications,
          ),
          if (lock.available)
            nav(
              Icons.lock_outline,
              l10n.settingsSecurity,
              l10n.settingsAppLock,
              SettingsSections.security,
            ),
          nav(
            Icons.shield_outlined,
            l10n.settingsPrivacy,
            l10n.settingsPrivacySub,
            SettingsSections.privacy,
          ),
        ],
      ),
      (
        title: l10n.settingsYourData,
        rows: [
          nav(
            Icons.mail_outline,
            l10n.settingsEmail,
            // No state while the store is still being read.
            switch (gmail) {
              GmailLoading() => null,
              NotLinked() => l10n.settingsEmailNotLinked,
              NeedsReconnect() => l10n.emailReconnect,
              _ => l10n.settingsEmailLinked,
            },
            SettingsSections.email,
          ),
          nav(
            Icons.tag,
            l10n.settingsCategories,
            l10n.settingsCategoriesSub,
            SettingsSections.categories,
          ),
          nav(
            Icons.description_outlined,
            android ? l10n.settingsData : l10n.settingsDataIos,
            android ? l10n.settingsDataSub : l10n.settingsDataSubIos,
            SettingsSections.statementImport,
          ),
          link(
            Icons.add_rounded,
            l10n.settingsAddPayment,
            l10n.settingsAddPaymentSub,
            Routes.add,
          ),
        ],
      ),
      if (ref.watch(scanToPayAvailableProvider))
        (
          title: l10n.settingsScan,
          rows: [
            nav(
              Icons.qr_code_scanner,
              l10n.settingsScan,
              null,
              SettingsSections.scan,
            ),
          ],
        ),
      (
        title: l10n.settingsAccount,
        rows: [
          row(
            l10n.settingsPlan,
            planName,
            ListRow(
              icon: Icons.star_outline,
              title: l10n.settingsPlan,
              chevron: true,
              footer: Text(
                planName,
                key: entitlement.unconfirmed
                    ? const ValueKey('settings-plan-unconfirmed')
                    : null,
                style: text.bodySmall!.copyWith(
                  color: context.fincyColors.soft,
                ),
              ),
              onTap: () =>
                  context.push(Routes.settingsOf(SettingsSections.plan)),
            ),
          ),
          nav(
            Icons.info_outline,
            l10n.settingsAbout,
            version.isEmpty ? null : '${l10n.aboutVersion} $version',
            SettingsSections.about,
          ),
          row(l10n.settingsSignOut, null, const _SignOutRow()),
          nav(
            Icons.delete_outline,
            l10n.settingsDelete,
            null,
            SettingsSections.deleteAccount,
          ),
        ],
      ),
    ];
    final settings = [for (final g in groups) ...g.rows];
    return ProfileFrame(
      title: l10n.settingsTitle,
      // Gmail stopped answering: the way back is on top of Settings.
      banner: gmail is NeedsReconnect
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.s12),
              child: FincyBanner(
                title: l10n.gmailStoppedBanner,
                actionLabel: l10n.gmailLinkAgain,
                onAction: () =>
                    context.push(Routes.settingsOf(SettingsSections.email)),
              ),
            )
          : null,
      children: [
        ListSearch<_Setting>(
          items: settings,
          text: (s) => s.text,
          builder: (context, shown) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final g in groups)
                if (g.rows.any(shown.contains))
                  RowGroup(
                    title: g.title,
                    rows: [
                      for (final s in g.rows)
                        if (shown.contains(s)) s.row,
                    ],
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Appearance: Paper and Ink drawn side by side, the two ways to let the app
/// pick, and Hide amounts.
class _AppearanceSection extends ConsumerWidget {
  const _AppearanceSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final choice = ref.watch(themeChoiceProvider);
    final shown = Theme.of(context).brightness;
    void set(ThemeChoice c) => unawaited(
      runGuarded(context, () => ref.read(themeChoiceProvider.notifier).set(c)),
    );
    // Switching an automatic choice off keeps what is on screen.
    final held = shown == Brightness.dark
        ? ThemeChoice.dark
        : ThemeChoice.light;
    Widget preview(ThemeChoice c, String key, FincyColors colors) => Expanded(
      child: _ThemeCard(
        key: ValueKey(key),
        label: c == ThemeChoice.light ? l10n.themePaper : l10n.themeInk,
        colors: colors,
        selected: choice == c,
        onTap: () => set(c),
      ),
    );
    return ProfileFrame(
      title: l10n.settingsAppearance,
      children: [
        const SizedBox(height: Space.s8),
        Row(
          children: [
            preview(ThemeChoice.light, 'theme-paper', FincyColors.light),
            const SizedBox(width: Space.s12),
            preview(ThemeChoice.dark, 'theme-ink', FincyColors.dark),
          ],
        ),
        RowGroup(
          rows: [
            SwitchRow(
              key: const ValueKey('theme-system'),
              icon: Icons.phone_android_rounded,
              title: l10n.themeMatchPhone,
              subtitle: l10n.themeMatchPhoneSub,
              value: choice == ThemeChoice.system,
              onChanged: (v) => set(v ? ThemeChoice.system : held),
            ),
            SwitchRow(
              key: const ValueKey('theme-auto'),
              icon: Icons.schedule_rounded,
              title: l10n.themeMatchTime,
              subtitle: l10n.themeMatchTimeSub,
              value: choice == ThemeChoice.auto,
              onChanged: (v) => set(v ? ThemeChoice.auto : held),
            ),
            SwitchRow(
              icon: Icons.visibility_off_outlined,
              title: l10n.settingsHideAmounts,
              subtitle: l10n.settingsHideAmountsSub,
              value: ref.watch(maskAmountsProvider),
              onChanged: (v) => runGuarded(
                context,
                () => ref.read(maskAmountsProvider.notifier).set(v),
              ),
            ),
            navRow(
              context,
              icon: Icons.swap_vert_rounded,
              title: l10n.settingsTabOrder,
              route: Routes.settingsOf('tab-order'),
            ),
          ],
        ),
      ],
    );
  }
}

/// One theme drawn in its own colours.
class _ThemeCard extends StatelessWidget {
  const _ThemeCard({
    super.key,
    required this.label,
    required this.colors,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final FincyColors colors;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final mine = context.fincyColors;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Radii.card),
        child: Column(
          children: [
            SizedBox(
              height: ProfileTokens.themeCardHeight,
              width: double.infinity,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.bg,
                  borderRadius: BorderRadius.circular(Radii.card),
                  border: Border.all(
                    color: selected ? mine.text : mine.line,
                    width: selected
                        ? ProfileTokens.themeSelectedStroke
                        : ProfileTokens.themeStroke,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(Space.s16),
                  child: MediaQuery.withNoTextScaling(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.bottomStart,
                      child: _MiniScreen(colors: colors),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: Space.s8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    label,
                    style: FincyType.body.copyWith(color: mine.text),
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: Space.s4),
                  Icon(Icons.check_rounded, color: mine.text),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// An example month drawn small, so a theme shows what it does to figures.
class _MiniScreen extends ConsumerWidget {
  const _MiniScreen({required this.colors});

  final FincyColors colors;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final month = DateFormat.MMMM(
      Localizations.localeOf(context).toString(),
    ).format(istDay(ref.watch(nowProvider)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.themePreviewSpent(month),
          style: FincyType.s.copyWith(color: colors.soft),
        ),
        Text(
          l10n.themePreviewAmount,
          style: FincyType.say34.copyWith(color: colors.text),
        ),
        for (final share in ProfileTokens.themePreviewLines)
          Padding(
            padding: const EdgeInsets.only(top: Space.s8),
            child: SizedBox(
              width: ProfileTokens.themePreviewWidth * share,
              height: ProfileTokens.themePreviewLine,
              child: ColoredBox(color: colors.faint),
            ),
          ),
      ],
    );
  }
}

/// Payment alerts: the switch, and on Android the Notification access that
/// makes alerts instant.
class _AlertsSection extends ConsumerStatefulWidget {
  const _AlertsSection();

  @override
  ConsumerState<_AlertsSection> createState() => _AlertsSectionState();
}

class _AlertsSectionState extends ConsumerState<_AlertsSection> {
  final _row = GlobalKey<_PaymentAlertsRowState>();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final android = ref.watch(platformProvider) == TargetPlatform.android;
    return ProfileFrame(
      title: l10n.settingsPaymentAlerts,
      bottom: ref.watch(paymentAlertsOnProvider)
          ? null
          : FincyButton(
              label: l10n.alertsTurnOn,
              onPressed: () => unawaited(_row.currentState?._change(true)),
            ),
      children: [
        CoverCard(
          pigment: Pigments.plain,
          child: Builder(
            builder: (context) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: Space.s48),
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: FrameTokens.posterMaxScale,
                  child: Text(
                    l10n.alertsHead,
                    style: FincyType.say34.copyWith(
                      color: context.fincyColors.text,
                    ),
                  ),
                ),
                const SizedBox(height: Space.s8),
                Text(
                  l10n.alertsHeadSub,
                  style: FincyType.p.copyWith(color: context.fincyColors.text),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: Space.s12),
        const AlertSample(),
        MorphSize(
          child: RowGroup(
            rows: [
              _PaymentAlertsRow(key: _row),
              // Android only: iPhone has no notification listener.
              if (android) const _NotificationAccessRow(),
            ],
          ),
        ),
        const SizedBox(height: Space.s12),
        Text(
          l10n.alertsTextStays,
          style: FincyType.s.copyWith(color: context.fincyColors.soft),
        ),
      ],
    );
  }
}

/// Security: the app lock, shut or open, with one button.
class _SecuritySection extends ConsumerStatefulWidget {
  const _SecuritySection();

  @override
  ConsumerState<_SecuritySection> createState() => _SecuritySectionState();
}

class _SecuritySectionState extends ConsumerState<_SecuritySection> {
  bool? _on;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    ref.read(appLockSettingsProvider).isEnabled().then((v) {
      if (mounted) setState(() => _on = v);
    });
  }

  Future<void> _set(bool on) async {
    setState(() => _busy = true);
    final ok = await runGuarded(
      context,
      () => ref.read(appLockSettingsProvider).setEnabled(on),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok) _on = on;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final on = _on;
    // A phone that cannot lock the app has no Settings row; a typed location
    // still lands here.
    final available = ref.watch(appLockSettingsProvider).available;
    return ProfileFrame(
      title: l10n.settingsSecurity,
      children: [
        CoverCard(
          pigment: Pigments.plain,
          child: Builder(
            builder: (context) {
              final ink = context.fincyColors.text;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const SizedBox(height: Space.s24),
                  Icon(
                    on == true ? Icons.lock_outline : Icons.lock_open_rounded,
                    color: ink,
                  ),
                  const SizedBox(height: Space.s16),
                  MediaQuery.withClampedTextScaling(
                    maxScaleFactor: FrameTokens.posterMaxScale,
                    child: Text(
                      !available
                          ? l10n.securityUnavailable
                          : on == true
                          ? l10n.securityLocked
                          : l10n.securityOpen,
                      textAlign: TextAlign.center,
                      style: FincyType.say34.copyWith(color: ink),
                    ),
                  ),
                  const SizedBox(height: Space.s16),
                  if (available)
                    FincyButton(
                      key: const ValueKey('app-lock-toggle'),
                      label: on == true
                          ? l10n.securityTurnOff
                          : l10n.securityTurnOn,
                      onPressed: on == null || _busy
                          ? null
                          : () => unawaited(_set(!on)),
                    ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: Space.s12),
        Text(
          l10n.securityAfter,
          style: FincyType.s.copyWith(color: context.fincyColors.soft),
        ),
      ],
    );
  }
}

/// About: the name and version, then the pages that go with it.
class _AboutSection extends ConsumerWidget {
  const _AboutSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final version = ref.watch(appVersionProvider);
    return ProfileFrame(
      title: l10n.settingsAbout,
      children: [
        CoverCard(
          pigment: Pigments.plain,
          child: Builder(
            builder: (context) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.aboutMadeIn,
                  style: FincyType.body.copyWith(
                    color: context.fincyColors.text,
                  ),
                ),
                const SizedBox(height: ProfileTokens.aboutGap),
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: FrameTokens.posterMaxScale,
                  child: Text(
                    'Fincy',
                    style: FincyType.n74.copyWith(
                      color: context.fincyColors.text,
                    ),
                  ),
                ),
                Text(
                  version.isEmpty
                      ? l10n.aboutLine
                      : '${l10n.aboutLine} ${l10n.aboutVersion} $version.',
                  style: FincyType.p.copyWith(color: context.fincyColors.soft),
                ),
              ],
            ),
          ),
        ),
        RowGroup(rows: aboutRows(context, ref)),
      ],
    );
  }
}

/// Sign out: the dialog says what goes, and offers signing out everywhere,
/// which asks once more.
class _SignOutRow extends ConsumerStatefulWidget {
  const _SignOutRow();

  @override
  ConsumerState<_SignOutRow> createState() => _SignOutRowState();
}

class _SignOutRowState extends ConsumerState<_SignOutRow> {
  bool _busy = false;

  Future<void> _ask() async {
    final l10n = AppLocalizations.of(context);
    // An iPhone has no inbox to read the payments back from.
    final note = ref.read(platformProvider) == TargetPlatform.iOS
        ? l10n.signOutNoteIos
        : l10n.signOutNote;
    final actions = ref.read(accountActionsProvider);
    final everywhere = await showFincyDialog<bool>(
      context,
      builder: (dialog) => SilkDialog(
        title: l10n.signOutTitle,
        goes: l10n.signOutGoes,
        stays: l10n.signOutStays,
        message: note,
        confirmLabel: l10n.signOutConfirm,
        destructive: true,
        onConfirm: () => Navigator.pop(dialog, false),
        secondaryLabel: l10n.signOutStay,
        onSecondary: () => Navigator.pop(dialog),
        child: FincyButton(
          key: const ValueKey('sign-out-all'),
          label: l10n.signOutAll,
          kind: FincyButtonKind.text,
          onPressed: () => Navigator.pop(dialog, true),
        ),
      ),
    );
    if (everywhere == null || !mounted) return;
    if (everywhere) {
      final sure = await showFincyDialog<bool>(
        context,
        builder: (dialog) => SilkDialog(
          title: l10n.signOutAllTitle,
          goes: l10n.signOutAllGoes,
          stays: l10n.signOutStays,
          message: note,
          confirmLabel: l10n.signOutAll,
          destructive: true,
          onConfirm: () => Navigator.pop(dialog, true),
          secondaryLabel: l10n.signOutStay,
          onSecondary: () => Navigator.pop(dialog, false),
        ),
      );
      if (sure != true || !mounted) return;
    }
    setState(() => _busy = true);
    final ok = await runGuarded(
      context,
      everywhere ? actions.signOutEverywhere : actions.signOut,
    );
    if (!ok && mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => ListRow(
    icon: Icons.logout,
    title: AppLocalizations.of(context).settingsSignOut,
    onTap: _busy ? null : () => unawaited(_ask()),
  );
}

/// The Notification access row (Android): the On or Off state, a tap for the
/// page that explains it, and a button that opens Android's Notification
/// access screen at once (the disclosure first while access is off).
class _NotificationAccessRow extends ConsumerWidget {
  const _NotificationAccessRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        navRow(
          context,
          icon: Icons.notifications_active_outlined,
          title: l10n.notifAccessTitle,
          subtitle: switch (ref.watch(notificationAccessProvider)) {
            true => l10n.settingsPaymentNotificationsOn,
            false => l10n.settingsPaymentNotificationsOff,
            null => null,
          },
          route: Routes.settingsOf(SettingsSections.paymentNotifications),
        ),
        Padding(
          padding: const EdgeInsets.only(left: Sizes.tile + Space.s12),
          child: TextButton(
            key: const ValueKey('notif-access-open'),
            onPressed: () => unawaited(openNotificationAccess(context, ref)),
            style: TextButton.styleFrom(
              minimumSize: const Size(0, Space.minTarget),
              padding: EdgeInsets.zero,
            ),
            child: Text(l10n.settingsNotificationAccessOpen),
          ),
        ),
      ],
    );
  }
}

/// The "Payment alerts" switch. It shows on while the stored flag is on and
/// the system notification permission is granted (read again on resume, so
/// allowing it in system settings brings alerts back).
///
/// Turning it on asks for the system notification permission and, on Android
/// with SMS access, for the SMS receiver permission after a short disclosure;
/// a refused notification permission keeps it off. With alerts on and the SMS
/// receiver permission missing, the subtitle says so and offers Allow.
class _PaymentAlertsRow extends ConsumerStatefulWidget {
  const _PaymentAlertsRow({super.key});

  @override
  ConsumerState<_PaymentAlertsRow> createState() => _PaymentAlertsRowState();
}

class _PaymentAlertsRowState extends ConsumerState<_PaymentAlertsRow>
    with WidgetsBindingObserver {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref
        ..invalidate(osNotificationsGrantedProvider)
        ..invalidate(receiveSmsMissingProvider);
    }
  }

  Future<void> _change(bool on) async {
    if (_busy) return;
    _busy = true;
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final flag = ref.read(paymentAlertsEnabledProvider.notifier);
    final host = ref.read(hostApiProvider);
    try {
      if (!on) {
        await flag.set(false);
        return;
      }
      final permission = ref.read(notificationPermissionProvider);
      final allowed =
          await permission.isGranted() || await permission.request();
      if (!mounted) return;
      ref.invalidate(osNotificationsGrantedProvider);
      if (!allowed) {
        showFincySnack(
          messenger,
          l10n.settingsPaymentAlertsDenied,
          actionLabel: l10n.settingsPaymentAlertsOpen,
          onAction: () => unawaited(host.openAppSettings()),
        );
        return;
      }
      final prompt = ref.read(receiveSmsPromptProvider);
      if (await prompt.needed() && mounted) {
        await prompt.discloseAndRequest(context);
      }
      ref.invalidate(receiveSmsMissingProvider);
      await flag.set(true);
    } on Object {
      showFincySnack(messenger, l10n.profileActionFailed);
      return;
    } finally {
      _busy = false;
    }
    // The switch is on whatever the first sync does; a failed one is retried
    // on the next resume.
    try {
      await ref.read(paymentAlertsProvider).sync();
    } on Object {
      // Nothing to tell the user.
    }
  }

  /// The Allow action: the same disclosure and system prompt as the app-open
  /// one (which is asked only once). A decline leaves alerts on.
  Future<void> _allowSms() async {
    if (_busy) return;
    _busy = true;
    try {
      await ref.read(receiveSmsPromptProvider).discloseAndRequest(context);
    } finally {
      _busy = false;
      ref.invalidate(receiveSmsMissingProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final on = ref.watch(paymentAlertsOnProvider);
    // Alerts also post as email and app notifications, so the switch shows
    // the choice. Without RECEIVE_SMS only the bank SMS part is missing, and
    // without Notification access (Android) instant alerts are: say so and
    // offer each. Nothing is said until the check answers, so the line never
    // flashes. Both needs: the SMS line first, access second.
    final needsSms = on && ref.watch(receiveSmsMissingProvider).value == true;
    final needsAccess = ref.watch(notificationAccessNeededProvider);
    final allowAccess = l10n.settingsPaymentAlertsAllowAccess;
    final accessSub = l10n.settingsPaymentAlertsNeedsAccess;
    void openAccess() => unawaited(openNotificationAccess(context, ref));
    return SwitchRow(
      icon: Icons.notifications_none,
      title: l10n.settingsPaymentAlerts,
      subtitle: needsSms
          ? l10n.settingsPaymentAlertsNeedsSms
          : needsAccess
          ? accessSub
          : l10n.settingsPaymentAlertsSub,
      action: needsSms
          ? l10n.settingsPaymentAlertsAllow
          : needsAccess
          ? allowAccess
          : null,
      onAction: needsSms ? () => unawaited(_allowSms()) : openAccess,
      extraSubtitle: needsSms && needsAccess ? accessSub : null,
      extraAction: needsSms && needsAccess ? allowAccess : null,
      onExtraAction: openAccess,
      value: on,
      onChanged: (v) => unawaited(_change(v)),
    );
  }
}

/// One of the pages under `/settings/:section`.
class SettingsSectionPage extends ConsumerWidget {
  const SettingsSectionPage({super.key, required this.section});

  final String section;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (section) {
      SettingsSections.notifications => const NotificationsSection(),
      SettingsSections.privacy => const _PrivacySection(),
      SettingsSections.tabOrder => const TabOrderPage(),
      SettingsSections.categories => const CategoriesSection(),
      SettingsSections.plan => const _PlanSection(),
      SettingsSections.statementImport => const ImportSection(),
      SettingsSections.export => const ExportSection(),
      SettingsSections.email => const EmailSection(),
      SettingsSections.scan => const ScanSection(),
      SettingsSections.paymentNotifications =>
        const PaymentNotificationsSection(),
      SettingsSections.appearance => const _AppearanceSection(),
      SettingsSections.alerts => const _AlertsSection(),
      SettingsSections.security => const _SecuritySection(),
      SettingsSections.about => const _AboutSection(),
      SettingsSections.deleteAccount => const _DeleteSection(),
      // Inside the settings frame, so the back button is there too.
      _ => ProfileFrame.state(
        title: AppLocalizations.of(context).settingsTitle,
        state: ErrorState(
          title: AppLocalizations.of(context).notFoundTitle,
          message: AppLocalizations.of(context).notFoundMessage,
          actionLabel: AppLocalizations.of(context).notFoundAction,
          onAction: () => context.go(Routes.home),
        ),
      ),
    };
  }
}

class _PrivacySection extends ConsumerWidget {
  const _PrivacySection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final ios = ref.watch(platformProvider) == TargetPlatform.iOS;
    final width = MediaQuery.sizeOf(context).width;
    // Only statements the app already makes, one to a card.
    final cards = [
      (l10n.privacyReadsHead, ios ? l10n.helpFaq1AIos : l10n.helpFaq1A),
      (l10n.privacyStaysHead, l10n.privacyStays),
      (l10n.privacySplitsHead, l10n.privacySplits),
    ];
    return ProfileFrame(
      title: l10n.settingsPrivacy,
      children: [
        SingleChildScrollView(
          key: const ValueKey('privacy-cards'),
          scrollDirection: Axis.horizontal,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, (head, body)) in cards.indexed) ...[
                  if (i > 0) const SizedBox(width: Space.s12),
                  SizedBox(
                    width: width * ProfileTokens.privacyCardShare,
                    child: FincyCard(
                      padding: const EdgeInsets.all(Space.screen),
                      child: Builder(
                        builder: (context) {
                          final ink = context.fincyColors.text;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: Space.s48),
                              MediaQuery.withClampedTextScaling(
                                maxScaleFactor: FrameTokens.posterMaxScale,
                                child: Text(
                                  head,
                                  style: FincyType.say34.copyWith(color: ink),
                                ),
                              ),
                              const SizedBox(height: Space.s8),
                              Text(
                                body,
                                style: FincyType.p.copyWith(color: ink),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        RowGroup(
          rows: [
            aboutLink(
              context,
              ref,
              icon: Icons.privacy_tip_outlined,
              title: l10n.aboutPrivacyPolicy,
              url: FincyConfig.privacyUrl,
            ),
          ],
        ),
      ],
    );
  }
}

/// Google Play's page for managing one subscription.
String playSubscriptionsUrl(String productId) =>
    'https://play.google.com/store/account/subscriptions'
    '?sku=$productId&package=com.fincy.fincy';

class _PlanSection extends ConsumerStatefulWidget {
  const _PlanSection();

  @override
  ConsumerState<_PlanSection> createState() => _PlanSectionState();
}

class _PlanSectionState extends ConsumerState<_PlanSection> {
  /// A restore was asked for in this visit, so its result shows.
  bool _asked = false;
  bool _calling = false;
  bool _manageFailed = false;

  Future<void> _manage() async {
    final ios = ref.read(platformProvider) == TargetPlatform.iOS;
    final url = ios
        ? _manageSubscriptionsUrl
        : playSubscriptionsUrl(
            ref.read(purchaseControllerProvider).plan.productId,
          );
    var ok = false;
    try {
      ok = await ref.read(urlOpenerProvider)(Uri.parse(url));
    } on Object {
      ok = false;
    }
    if (mounted) setState(() => _manageFailed = !ok);
  }

  Future<void> _restore() async {
    setState(() {
      _asked = true;
      _calling = true;
      _manageFailed = false;
    });
    await ref.read(purchaseControllerProvider.notifier).restore();
    if (mounted) setState(() => _calling = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final entitlement = ref.watch(entitlementProvider);
    final premium = entitlement.premium;
    final purchase = ref.watch(purchaseControllerProvider);
    final restoring = _calling || (_asked && purchase.busy);
    final (String? note, bool isError) = !_asked || restoring
        ? (_manageFailed ? (l10n.planManageFailed, true) : (null, false))
        : switch (purchase.progress) {
            PurchaseProgress.success => (l10n.planRestoreSuccess, false),
            PurchaseProgress.error || PurchaseProgress.accountLinkMissing => (
              l10n.planRestoreError,
              true,
            ),
            PurchaseProgress.owned => (l10n.planRestoreOwned, true),
            PurchaseProgress.offline => (l10n.paywallOffline, true),
            _ when purchase.awaiting.isNotEmpty => (
              l10n.paywallAwaiting,
              false,
            ),
            _ => (l10n.planRestoreNone, false),
          };
    return ProfileFrame(
      title: l10n.settingsPlan,
      bottom: premium
          ? null
          : FincyButton(
              label: l10n.planUpgrade,
              onPressed: () => context.push(Routes.paywall),
            ),
      children: [
        CoverCard(
          pigment: Pigments.plain,
          child: Builder(
            builder: (context) {
              final ink = context.fincyColors.text;
              final soft = FincyType.p.copyWith(
                color: context.fincyColors.soft,
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: Space.s48),
                  Morph(
                    child: KeyedSubtree(
                      key: ValueKey(entitlement.unconfirmed),
                      child: entitlement.unconfirmed
                          ? Text(
                              l10n.paywallUnconfirmed,
                              key: const ValueKey('plan-unconfirmed'),
                              style: soft,
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                MediaQuery.withClampedTextScaling(
                                  maxScaleFactor: FrameTokens.posterMaxScale,
                                  child: Text(
                                    premium ? l10n.planPremium : l10n.planFree,
                                    style: FincyType.say34.copyWith(color: ink),
                                  ),
                                ),
                                const SizedBox(height: Space.s8),
                                Text(
                                  premium
                                      ? l10n.planPremiumBody
                                      : l10n.planFreeBody,
                                  style: soft,
                                ),
                              ],
                            ),
                    ),
                  ),
                  Reveal(
                    child: !premium && !entitlement.unconfirmed
                        ? const _PlanUsage()
                        : null,
                  ),
                ],
              );
            },
          ),
        ),
        Reveal(
          child: entitlement.unconfirmed
              ? null
              : Padding(
                  padding: const EdgeInsets.only(top: Space.s24),
                  child: PlanTable(premium: premium),
                ),
        ),
        RowGroup(
          rows: [
            ListRow(
              icon: Icons.credit_card_outlined,
              title: l10n.planManage,
              trailing: Icon(Icons.open_in_new, color: colors.text3),
              onTap: _manage,
            ),
            ListRow(
              icon: Icons.restore,
              title: restoring ? l10n.planRestoring : l10n.planRestore,
              trailing: restoring
                  ? const SizedBox.square(
                      dimension: Space.s24,
                      child: CircularProgressIndicator(
                        strokeWidth: Sizes.spinnerStroke,
                      ),
                    )
                  : null,
              onTap: restoring ? null : _restore,
            ),
          ],
        ),
        Reveal(
          child: note == null
              ? null
              : Padding(
                  padding: const EdgeInsets.only(top: Space.s16),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      note,
                      style: text.bodyMedium!.copyWith(
                        color: isError ? colors.error : colors.text2,
                      ),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

/// A full-screen confirmation: [confirm] asks a last time, then [action] runs
/// and shows its failure here.
/// What this Free plan is using. A line that is not known (offline, not read
/// yet) is left out rather than guessed.
class _PlanUsage extends ConsumerWidget {
  const _PlanUsage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final splits = ref.watch(_splitsTodayProvider).value;
    final budgets = ref.watch(budgetViewsProvider).value;
    // Budgets kept from Premium still work, so "one overall" would be wrong.
    final onlyOverall =
        budgets != null &&
        budgets.every((b) => b.category == null && b.custom == null);
    Widget row(String label, String value) => Container(
      constraints: const BoxConstraints(minHeight: Sizes.pillHeight),
      padding: const EdgeInsets.symmetric(vertical: Space.s8),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.line)),
      ),
      child: MergeSemantics(
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: Space.s12,
          children: [
            Text(label, style: FincyType.p.copyWith(color: colors.text)),
            Text(value, style: FincyType.body.copyWith(color: colors.text)),
          ],
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: Space.s16),
      child: MorphSize(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (splits != null) ...[
              row(
                l10n.planUsageSplits,
                l10n.planUsageOf(
                  splits,
                  splits <= freeDailySplits
                      ? freeDailySplits
                      : freeDailySplits + waitDailySplits,
                ),
              ),
              // The free three; the count above says the rest.
              ExcludeSemantics(
                child: Row(
                  children: [
                    for (var i = 0; i < freeDailySplits; i++)
                      Expanded(
                        child: Container(
                          height: Space.s4,
                          margin: const EdgeInsets.only(
                            right: Space.s4,
                            bottom: Space.s8,
                          ),
                          color: i < splits ? colors.text : colors.line,
                        ),
                      ),
                  ],
                ),
              ),
            ],
            row(l10n.planUsageHistory, l10n.planUsageLast(freeHistoryMonths)),
            if (onlyOverall) row(l10n.planUsageBudgets, l10n.planUsageOne),
          ],
        ),
      ),
    );
  }
}

/// What is still open with friends, as the Splits overview counts it. Shown
/// only when the server's totals are read (never a zero for "not known"), and
/// it never stands in the way of deleting.
class _OpenBalances extends ConsumerStatefulWidget {
  const _OpenBalances();

  @override
  ConsumerState<_OpenBalances> createState() => _OpenBalancesState();
}

class _OpenBalancesState extends ConsumerState<_OpenBalances> {
  BalanceSummary? _summary;
  PendingState? _pending;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  /// Read once, with no subscription: this page waits under the re-verify
  /// page, and a provider resuming there would rebuild during a build.
  Future<void> _read() async {
    try {
      final summary = await ref
          .read(splitsRepositoryProvider)
          .summary(istNow(ref.read(nowProvider)));
      final pending = await ref.read(pendingPeopleProvider.future);
      if (mounted) {
        setState(() {
          _summary = summary;
          _pending = pending;
        });
      }
    } on Object {
      // Not known: the rows stay away.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final summary = _summary;
    final pending = _pending;
    if (summary == null || pending == null) return const Reveal();
    final owed = owedToYouTotal(summary, pending) ?? 0;
    final owe = pending.members
        .map((m) => pending.net(m.id))
        .where((n) => n < 0)
        .fold(summary.youOwe, (a, n) => a - n);
    if (owed <= 0 && owe <= 0) return const Reveal();
    Widget line(String words) => Padding(
      padding: const EdgeInsets.only(top: Space.s12),
      child: Text(words, style: FincyType.p.copyWith(color: colors.soft)),
    );
    return Reveal(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: Space.s12),
          if (owed > 0) line(l10n.deleteOwed(formatRupees(Paise(owed)))),
          if (owe > 0) line(l10n.deleteOwe(formatRupees(Paise(owe)))),
          // Not a ListRow: this sits where the height is measured up front.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Space.s12,
            children: [
              Text(
                l10n.deleteSettleFirst,
                style: FincyType.p.copyWith(color: colors.soft),
              ),
              FincyButton(
                key: const ValueKey('delete-settle-first'),
                label: l10n.deleteOpenSplits,
                kind: FincyButtonKind.text,
                expand: false,
                onPressed: () => context.push(Routes.splitsOverview),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Splits made today (IST), as the server counts them; null when not known.
final _splitsTodayProvider = FutureProvider.autoDispose<int?>((ref) async {
  try {
    final allowance = await ref.watch(splitsRepositoryProvider).allowance();
    return allowance.splitsToday;
  } on Object {
    return null;
  }
});

class _ConfirmScreen extends StatefulWidget {
  const _ConfirmScreen({
    required this.heading,
    required this.confirmLabel,
    required this.confirm,
    required this.action,
    this.extra = const [],
  });

  final String heading;
  final String confirmLabel;
  final Future<bool> Function() confirm;
  final Future<void> Function() action;

  /// Further notes under the heading.
  final List<Widget> extra;

  @override
  State<_ConfirmScreen> createState() => _ConfirmScreenState();
}

class _ConfirmScreenState extends State<_ConfirmScreen> {
  bool _busy = false;

  /// The failure, shown above the pinned buttons: a snackbar would cover them.
  String? _error;

  Future<void> _run() async {
    if (!await widget.confirm() || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final ok = await runGuarded(
      context,
      widget.action,
      onError: (message) => _error = message,
    );
    if (mounted && !ok) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return ProfileFrame.state(
      title: l10n.settingsDelete,
      state: _PinnedActions(
        top: [
          const SizedBox(height: Space.s24),
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: FrameTokens.posterMaxScale,
            child: Text(
              widget.heading,
              style: FincyType.say34.copyWith(color: context.fincyColors.text),
            ),
          ),
          ...widget.extra,
          Reveal(
            child: _error == null
                ? null
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: Space.s16),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _error!,
                          key: const ValueKey('confirm-error'),
                          style: text.bodyMedium!.copyWith(
                            color: context.fincyColors.error,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
        bottom: [
          FincyButton(
            key: const ValueKey('delete-account'),
            label: widget.confirmLabel,
            kind: FincyButtonKind.destructive,
            onPressed: _busy ? null : () => unawaited(_run()),
          ),
          const SizedBox(height: Space.s12),
          FincyButton(
            label: l10n.cancel,
            kind: FincyButtonKind.text,
            onPressed: _busy ? null : () => context.pop(),
          ),
        ],
      ),
    );
  }
}

/// A scrolling body whose [bottom] actions sit at the foot of the screen when
/// the content is short, and scroll with it when it is long.
class _PinnedActions extends StatelessWidget {
  const _PinnedActions({required this.top, required this.bottom});

  final List<Widget> top;
  final List<Widget> bottom;

  @override
  Widget build(BuildContext context) => CustomScrollView(
    slivers: [
      SliverFillRemaining(
        hasScrollBody: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            Space.screen,
            Space.s8,
            Space.screen,
            FincyContentInset.of(context) + Space.s24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...top,
              const Spacer(),
              const SizedBox(height: Space.s24),
              ...bottom,
            ],
          ),
        ),
      ),
    ],
  );
}

/// Apple's page for cancelling a subscription.
const _manageSubscriptionsUrl = 'https://apps.apple.com/account/subscriptions';

class _DeleteSection extends ConsumerStatefulWidget {
  const _DeleteSection();

  @override
  ConsumerState<_DeleteSection> createState() => _DeleteSectionState();
}

class _DeleteSectionState extends ConsumerState<_DeleteSection> {
  bool _dataRemains = false;

  Future<void> _delete() async {
    final actions = ref.read(accountActionsProvider);
    // Read now: deleting signs out, which leaves this page.
    final router = GoRouter.of(context);
    try {
      DeleteOutcome outcome;
      try {
        outcome = await actions.deleteAccount();
      } on ReauthNeedsPhone {
        // Phone and Truecaller users confirm their number here, without
        // signing out (which would also wipe people kept only on this phone).
        if (!mounted) rethrow;
        final token = await context.push<String>(Routes.reverify);
        if (token == null || !mounted) throw const ReauthNeedsPhone();
        outcome = await actions.deleteAccount(verifiedToken: token);
      }
      router.go(Routes.accountDeletedAs(outcome.name));
    } on DataNotCleared {
      setState(() => _dataRemains = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Morph(
      fill: true,
      child: KeyedSubtree(key: ValueKey(_dataRemains), child: _body(context)),
    );
  }

  Widget _body(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_dataRemains) {
      final text = Theme.of(context).textTheme;
      return ProfileFrame.state(
        title: l10n.settingsAccount,
        state: _PinnedActions(
          top: [
            const SizedBox(height: Space.s24),
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: FrameTokens.posterMaxScale,
              child: Text(
                l10n.deleteDataRemainsTitle,
                style: FincyType.say48.copyWith(
                  color: context.fincyColors.text,
                ),
              ),
            ),
            const SizedBox(height: Space.s12),
            Text(
              ref.watch(platformProvider) == TargetPlatform.iOS
                  ? l10n.deleteDataRemainsMessageIos
                  : l10n.deleteDataRemainsMessage,
              style: text.bodyMedium!.copyWith(
                color: context.fincyColors.text2,
              ),
            ),
          ],
          bottom: [
            FincyButton(
              label: l10n.deleteDataRemainsContinue,
              onPressed: ref.read(accountActionsProvider).leave,
            ),
          ],
        ),
      );
    }
    final entitlement = ref.watch(entitlementProvider);
    // Only a store purchase renews; referral and comp (support grant) Premium have nothing to cancel.
    final subscribed = entitlement.premium && entitlement.source == 'store';
    final ios = ref.watch(platformProvider) == TargetPlatform.iOS;
    final text = Theme.of(context).textTheme;
    final gone = [l10n.deleteGoneAccount, l10n.deleteGonePhone];
    return _ConfirmScreen(
      heading: l10n.deleteHeading,
      confirmLabel: l10n.settingsDelete,
      confirm: () async {
        final sure = await showFincyDialog<bool>(
          context,
          builder: (dialog) => SilkDialog(
            title: l10n.deleteTitle,
            goes: l10n.deleteGoes,
            stays: l10n.deleteStays,
            message: l10n.deleteNote,
            confirmLabel: l10n.deleteConfirm,
            destructive: true,
            onConfirm: () => Navigator.pop(dialog, true),
            secondaryLabel: l10n.deleteKeep,
            onSecondary: () => Navigator.pop(dialog, false),
          ),
        );
        return sure ?? false;
      },
      action: _delete,
      extra: [
        const SizedBox(height: Space.s16),
        const SizedBox(height: Space.s24),
        Semantics(
          header: true,
          child: Text(
            l10n.deleteGoneTitle,
            style: FincyType.heading.copyWith(color: context.fincyColors.text),
          ),
        ),
        for (final line in gone)
          Padding(
            padding: const EdgeInsets.only(top: Space.s12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.close_rounded, color: context.fincyColors.error),
                const SizedBox(width: Space.s12),
                Expanded(
                  child: Text(
                    line,
                    style: FincyType.body.copyWith(
                      color: context.fincyColors.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (subscribed) ...[
          const SizedBox(height: Space.s16),
          Text(
            ios ? l10n.deleteSubscriptionIos : l10n.deleteSubscriptionAndroid,
            key: const ValueKey('delete-subscription'),
            style: text.bodyMedium!.copyWith(color: context.fincyColors.text2),
          ),
          if (ios) ...[
            const SizedBox(height: Space.s12),
            FincyButton(
              key: const ValueKey('delete-manage-subscription'),
              label: l10n.deleteManageSubscription,
              kind: FincyButtonKind.secondary,
              onPressed: () => ref.read(urlOpenerProvider)(
                Uri.parse(_manageSubscriptionsUrl),
              ),
            ),
          ],
        ],
        const _OpenBalances(),
      ],
    );
  }
}
