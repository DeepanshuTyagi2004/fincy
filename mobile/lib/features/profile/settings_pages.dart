import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/auth/entitlement.dart';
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
import '../shell/fincy_snack.dart';
import '../../app/routes.dart';
import '../../app/scan_to_pay.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/profile_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/list_row.dart';
import '../../widgets/orb.dart';
import '../../widgets/pill.dart';
import '../../widgets/rings.dart';
import '../../widgets/states.dart';
import '../splits/url_opener.dart';
import 'categories_section.dart';
import 'email_section.dart';
import 'profile_frame.dart';
import 'settings_extra_pages.dart';
import 'tab_order_page.dart';
import 'profile_providers.dart';
import '../../widgets/fincy_segmented.dart';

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
  static const signOut = 'signout';
  static const deleteAccount = 'delete';
}

String _themeLabel(AppLocalizations l10n, ThemeChoice c) => switch (c) {
  ThemeChoice.system => l10n.themeSystem,
  ThemeChoice.dark => l10n.themeDark,
  ThemeChoice.light => l10n.themeLight,
  ThemeChoice.auto => l10n.themeAuto,
};

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final choice = ref.watch(themeChoiceProvider);
    final lock = ref.watch(appLockSettingsProvider);
    final profile = ref.watch(profileProvider);
    final user = profile.hasError ? null : profile.value;
    final entitlement = ref.watch(entitlementProvider);
    final hidden = ref.watch(maskAmountsProvider);
    Widget nav(IconData icon, String title, String section) => navRow(
      context,
      icon: icon,
      title: title,
      route: Routes.settingsOf(section),
    );
    return ProfileFrame(
      title: l10n.settingsTitle,
      children: [
        Row(
          children: [
            Rings(
              size: ProfileTokens.settingsRings,
              ringCount: 2,
              center: Orb(
                id: 'me',
                hue: user?.orbHue,
                size: ProfileTokens.smallOrb,
                label: l10n.profileOrbLabel,
              ),
            ),
            const SizedBox(width: Space.s8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (user != null) ...[
                    Text(
                      user.name,
                      maxLines: ProfileTokens.nameMaxLines,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleLarge,
                    ),
                    if (user.phone != null)
                      Text(
                        displayPhone(user.phone!),
                        style: text.bodyMedium!.copyWith(color: colors.text3),
                      ),
                  ] else if (profile.hasError) ...[
                    // The rest of Settings works without the profile: say it
                    // did not load and offer the retry, instead of a blank.
                    Text(
                      l10n.profileLoadErrorTitle,
                      style: text.titleMedium!.copyWith(color: colors.text2),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, Space.minTarget),
                        alignment: AlignmentDirectional.centerStart,
                      ),
                      onPressed: () => ref.invalidate(profileProvider),
                      child: Text(l10n.profileRetry),
                    ),
                  ],
                  const SizedBox(height: Space.s8),
                  if (entitlement.unconfirmed)
                    Text(
                      l10n.paywallUnconfirmed,
                      key: const ValueKey('settings-plan-unconfirmed'),
                      style: text.bodySmall!.copyWith(color: colors.text3),
                    )
                  else
                    FincyPill(
                      label: entitlement.premium
                          ? l10n.planPremium
                          : l10n.planFree,
                    ),
                ],
              ),
            ),
          ],
        ),
        RowGroup(
          title: l10n.settingsAppearance,
          rows: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.s12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(l10n.settingsTheme, style: text.titleMedium),
                  ),
                  const SizedBox(height: Space.s8),
                  FincySegmented(
                    keyPrefix: 'theme',
                    labels: [
                      for (final c in ThemeChoice.values) _themeLabel(l10n, c),
                    ],
                    selected: choice.index,
                    onChanged: (i) => runGuarded(
                      context,
                      () => ref
                          .read(themeChoiceProvider.notifier)
                          .set(ThemeChoice.values[i]),
                    ),
                  ),
                ],
              ),
            ),
            nav(
              Icons.swap_horiz_rounded,
              l10n.settingsTabOrder,
              SettingsSections.tabOrder,
            ),
            SwitchRow(
              icon: Icons.visibility_off_outlined,
              title: l10n.settingsHideAmounts,
              subtitle: l10n.settingsHideAmountsSub,
              value: hidden,
              onChanged: (v) => runGuarded(
                context,
                () => ref.read(maskAmountsProvider.notifier).set(v),
              ),
            ),
          ],
        ),
        if (lock.available)
          RowGroup(
            title: l10n.settingsSecurity,
            rows: [_AppLockRow(settings: lock)],
          ),
        RowGroup(
          title: l10n.settingsYourData,
          rows: [
            nav(
              Icons.notifications_outlined,
              l10n.settingsNotifications,
              SettingsSections.notifications,
            ),
            nav(
              Icons.shield_outlined,
              l10n.settingsPrivacy,
              SettingsSections.privacy,
            ),
            nav(
              Icons.tag,
              l10n.settingsCategories,
              SettingsSections.categories,
            ),
            // Android only: iPhone has no SMS inbox to read again.
            if (ref.watch(platformProvider) == TargetPlatform.android)
              nav(
                Icons.receipt_long_outlined,
                l10n.settingsImport,
                SettingsSections.statementImport,
              ),
            navRow(
              context,
              icon: Icons.picture_as_pdf_outlined,
              title: l10n.settingsStatement,
              subtitle: l10n.statementSettingsBody,
              route: Routes.statementImport,
            ),
            nav(Icons.ios_share, l10n.settingsExport, SettingsSections.export),
            navRow(
              context,
              icon: Icons.mail_outline,
              title: l10n.settingsEmail,
              // No state while the store is still being read.
              subtitle: switch (ref.watch(gmailStateProvider)) {
                GmailLoading() => null,
                NotLinked() => l10n.settingsEmailNotLinked,
                _ => l10n.settingsEmailLinked,
              },
              route: Routes.settingsOf(SettingsSections.email),
            ),
            const _PaymentAlertsRow(),
            // Android only: iPhone has no notification listener.
            if (ref.watch(platformProvider) == TargetPlatform.android)
              const _NotificationAccessRow(),
          ],
        ),
        if (ref.watch(scanToPayAvailableProvider))
          RowGroup(
            title: l10n.settingsScan,
            rows: [
              nav(
                Icons.qr_code_scanner,
                l10n.settingsScan,
                SettingsSections.scan,
              ),
            ],
          ),
        RowGroup(
          title: l10n.settingsPlan,
          rows: [
            nav(Icons.star_outline, l10n.settingsPlan, SettingsSections.plan),
          ],
        ),
        RowGroup(title: l10n.settingsAbout, rows: aboutRows(context, ref)),
        RowGroup(
          title: l10n.settingsAccount,
          rows: [
            nav(Icons.logout, l10n.settingsSignOut, SettingsSections.signOut),
            nav(
              Icons.delete_outline,
              l10n.settingsDelete,
              SettingsSections.deleteAccount,
            ),
          ],
        ),
      ],
    );
  }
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
  const _PaymentAlertsRow();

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

class _AppLockRow extends StatefulWidget {
  const _AppLockRow({required this.settings});

  final AppLockSettings settings;

  @override
  State<_AppLockRow> createState() => _AppLockRowState();
}

class _AppLockRowState extends State<_AppLockRow> {
  bool? _on;

  @override
  void initState() {
    super.initState();
    widget.settings.isEnabled().then((v) {
      if (mounted) setState(() => _on = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SwitchRow(
      icon: Icons.lock_outline,
      title: l10n.settingsAppLock,
      value: _on ?? false,
      onChanged: _on == null
          ? null
          : (v) async {
              final ok = await runGuarded(
                context,
                () => widget.settings.setEnabled(v),
              );
              if (ok && mounted) setState(() => _on = v);
            },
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
      SettingsSections.signOut => const _SignOutSection(),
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
    final colors = context.fincyColors;
    return asyncFrame(
      context,
      ref,
      title: l10n.settingsPrivacy,
      provider: profileProvider,
      builder: (user) => ProfileFrame(
        title: l10n.settingsPrivacy,
        children: [
          Text(
            l10n.privacyBody,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium!.copyWith(color: colors.text2),
          ),
          RowGroup(
            rows: [
              SwitchRow(
                icon: Icons.groups_outlined,
                title: l10n.privacyRegistryTitle,
                subtitle: l10n.privacyRegistrySubtitle,
                value: user.registryOptIn,
                onChanged: (v) => runGuarded(
                  context,
                  () => ref.read(profileProvider.notifier).setRegistryOptIn(v),
                ),
              ),
            ],
          ),
        ],
      ),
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
        if (entitlement.unconfirmed)
          Text(
            l10n.paywallUnconfirmed,
            key: const ValueKey('plan-unconfirmed'),
            style: text.bodyMedium!.copyWith(color: colors.text2),
          )
        else ...[
          Text(
            premium ? l10n.planPremium : l10n.planFree,
            style: text.headlineMedium,
          ),
          const SizedBox(height: Space.s8),
          Text(
            premium ? l10n.planPremiumBody : l10n.planFreeBody,
            style: text.bodyMedium!.copyWith(color: colors.text2),
          ),
        ],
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
        if (note != null)
          Padding(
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
      ],
    );
  }
}

/// A full-screen confirmation that runs [action] and shows its failure.
class _ConfirmScreen extends StatefulWidget {
  const _ConfirmScreen({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.destructive,
    required this.action,
    this.extra = const [],
    this.secondLabel,
    this.secondAction,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final bool destructive;
  final Future<void> Function() action;

  /// Further notes under the message.
  final List<Widget> extra;
  final String? secondLabel;
  final Future<void> Function()? secondAction;

  @override
  State<_ConfirmScreen> createState() => _ConfirmScreenState();
}

class _ConfirmScreenState extends State<_ConfirmScreen> {
  bool _busy = false;

  /// The failure, shown above the pinned buttons: a snackbar would cover them.
  String? _error;

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final ok = await runGuarded(
      context,
      action,
      onError: (message) => _error = message,
    );
    if (mounted && !ok) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return ProfileFrame.state(
      title: widget.title,
      state: _PinnedActions(
        top: [
          Center(
            child: Rings(
              size: ProfileTokens.pageRings,
              ringCount: 2,
              center: Icon(
                widget.destructive ? Icons.warning_amber_rounded : Icons.logout,
                size: ProfileTokens.pageOrb / 2,
                color: widget.destructive
                    ? context.fincyColors.error
                    : context.fincyColors.accent,
              ),
            ),
          ),
          const SizedBox(height: Space.s16),
          Text(widget.title, style: text.headlineMedium),
          const SizedBox(height: Space.s8),
          Text(
            widget.message,
            style: text.bodyMedium!.copyWith(color: context.fincyColors.text2),
          ),
          ...widget.extra,
          if (_error != null) ...[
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
        ],
        bottom: [
          FincyButton(
            label: widget.confirmLabel,
            kind: widget.destructive
                ? FincyButtonKind.destructive
                : FincyButtonKind.primary,
            onPressed: _busy ? null : () => _run(widget.action),
          ),
          if (widget.secondAction != null) ...[
            const SizedBox(height: Space.s12),
            FincyButton(
              label: widget.secondLabel!,
              kind: FincyButtonKind.secondary,
              onPressed: _busy ? null : () => _run(widget.secondAction!),
            ),
          ],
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

class _SignOutSection extends ConsumerWidget {
  const _SignOutSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final actions = ref.read(accountActionsProvider);
    return _ConfirmScreen(
      title: l10n.signOutTitle,
      // An iPhone has no inbox to read the payments back from.
      message: ref.watch(platformProvider) == TargetPlatform.iOS
          ? l10n.signOutMessageIos
          : l10n.signOutMessage,
      confirmLabel: l10n.signOutConfirm,
      destructive: false,
      action: actions.signOut,
      secondLabel: l10n.signOutAll,
      secondAction: actions.signOutEverywhere,
    );
  }
}

class _DeleteSection extends ConsumerStatefulWidget {
  const _DeleteSection();

  @override
  ConsumerState<_DeleteSection> createState() => _DeleteSectionState();
}

class _DeleteSectionState extends ConsumerState<_DeleteSection> {
  bool _dataRemains = false;

  Future<void> _delete() async {
    final actions = ref.read(accountActionsProvider);
    try {
      try {
        await actions.deleteAccount();
      } on ReauthNeedsPhone {
        // Phone and Truecaller users confirm their number here, without
        // signing out (which would also wipe people kept only on this phone).
        if (!mounted) rethrow;
        final token = await context.push<String>(Routes.reverify);
        if (token == null || !mounted) throw const ReauthNeedsPhone();
        await actions.deleteAccount(verifiedToken: token);
      }
    } on DataNotCleared {
      setState(() => _dataRemains = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_dataRemains) {
      final text = Theme.of(context).textTheme;
      return ProfileFrame.state(
        title: l10n.deleteDataRemainsTitle,
        state: _PinnedActions(
          top: [
            Center(
              child: Rings(
                size: ProfileTokens.pageRings,
                ringCount: 2,
                center: Icon(
                  Icons.info_outline,
                  size: ProfileTokens.pageOrb / 2,
                  color: context.fincyColors.accent,
                ),
              ),
            ),
            const SizedBox(height: Space.s16),
            Text(l10n.deleteDataRemainsTitle, style: text.headlineMedium),
            const SizedBox(height: Space.s8),
            Text(
              l10n.deleteDataRemainsMessage,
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
    return _ConfirmScreen(
      title: l10n.deleteTitle,
      message: l10n.deleteMessage,
      confirmLabel: l10n.deleteConfirm,
      destructive: true,
      action: _delete,
      extra: [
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
      ],
    );
  }
}
