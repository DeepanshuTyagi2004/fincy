import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/frame_tokens.dart';
import '../../app/auth/entitlement.dart';
import '../../app/fincy_config.dart';
import '../../app/import_controller.dart';
import '../../app/notification_ingest.dart';
import '../../app/providers.dart';
import '../../app/refresh_actions.dart';
import '../../app/push.dart';
import '../../app/routes.dart';
import '../../app/scan_to_pay.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/list_row.dart';
import '../../widgets/locked_card.dart';
import '../inbox/inbox_store.dart';
import '../inbox/notice_prefs.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/silk_panel.dart';
import '../onboarding/notification_access_copy.dart';
import '../../platform/upi_handoff.dart' show UpiApp;
import '../scan/upi_app_choice.dart';
import '../shell/fincy_snack.dart';
import '../splits/people_repository.dart';
import '../splits/url_opener.dart';
import 'ledger_csv.dart';
import 'profile_frame.dart';
import 'profile_providers.dart';

/// A short note under a section's rows. Announced when it changes.
class _Note extends StatelessWidget {
  const _Note(this.message, {this.error = false});

  final String message;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Padding(
      padding: const EdgeInsets.only(top: Space.s16),
      child: Semantics(
        liveRegion: true,
        child: Text(
          message,
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(
            color: error ? colors.error : colors.text2,
          ),
        ),
      ),
    );
  }
}

/// Which notice types reach the inbox.
class NotificationsSection extends ConsumerWidget {
  const NotificationsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final on = ref.watch(noticePrefsProvider);
    Widget row(InboxKind kind, IconData icon, String title, String sub) =>
        SwitchRow(
          icon: icon,
          title: title,
          subtitle: sub,
          value: on.contains(kind),
          onChanged: (v) => runGuarded(
            context,
            () => ref.read(noticePrefsProvider.notifier).set(kind, v),
          ),
        );
    return ProfileFrame(
      title: l10n.settingsNotifications,
      children: [
        Text(
          l10n.notifyIntro,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium!.copyWith(color: context.fincyColors.text2),
        ),
        RowGroup(
          rows: [
            row(
              InboxKind.payment,
              Icons.north_east_rounded,
              l10n.notifyPayments,
              l10n.notifyPaymentsSub,
            ),
            row(
              InboxKind.pattern,
              Icons.auto_awesome_outlined,
              l10n.notifyPatterns,
              l10n.notifyPatternsSub,
            ),
          ],
        ),
        const RowGroup(rows: [_SplitUpdatesRow()]),
        RowGroup(
          title: l10n.notifyInstant,
          rows: [
            navRow(
              context,
              icon: Icons.chat_bubble_outline,
              title: l10n.settingsPaymentAlerts,
              subtitle: l10n.settingsAlertsRowSub,
              // The section id of SettingsSections.alerts.
              route: Routes.settingsOf('alerts'),
            ),
          ],
        ),
      ],
    );
  }
}

/// The "Split updates" switch: push notifications about invites and splits,
/// kept on the server (`splitPush`). It flips at once and goes back when the
/// save fails.
class _SplitUpdatesRow extends ConsumerStatefulWidget {
  const _SplitUpdatesRow();

  @override
  ConsumerState<_SplitUpdatesRow> createState() => _SplitUpdatesRowState();
}

class _SplitUpdatesRowState extends ConsumerState<_SplitUpdatesRow> {
  // The last value the server confirmed (or the one being saved), not a guess:
  // null until the profile has been read.
  bool? _on;

  Future<void> _change(bool on) async {
    final before = _on;
    final messenger = ScaffoldMessenger.of(context);
    final failed = AppLocalizations.of(context).profileActionFailed;
    setState(() => _on = on);
    try {
      await ref.read(peopleRepositoryProvider).setSplitPush(on);
      if (on) unawaited(ref.read(pushServiceProvider).allow());
      ref.invalidate(profileProvider);
    } on Object {
      if (mounted) setState(() => _on = before);
      showFincySnack(messenger, failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // A fresh profile read replaces the local value.
    ref.listen(profileProvider, (_, next) {
      final v = next.value?.splitPush;
      if (v != null && v != _on) setState(() => _on = v);
    });
    final known = _on ?? ref.watch(profileProvider).value?.splitPush;
    return SwitchRow(
      icon: Icons.group_outlined,
      title: l10n.notifySplits,
      subtitle: l10n.notifySplitsSub,
      value: known ?? false,
      // Disabled until the real value is known (loading, or failed to load).
      onChanged: known == null ? null : (v) => unawaited(_change(v)),
    );
  }
}

/// Scan to pay: the on/off switch and the gesture guide.
class ScanSection extends ConsumerWidget {
  const ScanSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return ProfileFrame(
      title: l10n.settingsScan,
      children: [
        Text(
          l10n.settingsScanNote,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium!.copyWith(color: context.fincyColors.text2),
        ),
        RowGroup(
          rows: [
            SwitchRow(
              icon: Icons.qr_code_scanner,
              title: l10n.settingsScanSwitch,
              subtitle: l10n.settingsScanSwitchSub,
              value: ref.watch(scanToPayProvider),
              onChanged: (v) => runGuarded(
                context,
                () => ref.read(scanToPayProvider.notifier).set(v),
              ),
            ),
            const _DefaultUpiAppRow(),
            navRow(
              context,
              icon: Icons.touch_app_outlined,
              title: l10n.settingsScanGuide,
              subtitle: l10n.settingsScanGuideSub,
              route: Routes.scanGuide,
            ),
          ],
        ),
      ],
    );
  }
}

/// The UPI app Scan to pay opens: its icon and name, or "Ask on first scan".
/// Tapping lists the installed apps and saves the pick.
class _DefaultUpiAppRow extends ConsumerWidget {
  const _DefaultUpiAppRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final saved = ref.watch(defaultUpiAppProvider).value;
    final apps = ref.watch(upiAppsProvider).value ?? const <UpiApp>[];
    final current = apps.where((a) => a.packageName == saved).firstOrNull;
    return ListRow(
      icon: current == null ? Icons.account_balance_wallet_outlined : null,
      leading: current == null ? null : UpiAppIcon(current.icon),
      title: l10n.settingsScanApp,
      subtitle: current?.label ?? l10n.settingsScanAppAsk,
      trailing: Icon(Icons.chevron_right, color: context.fincyColors.text3),
      onTap: () => _pick(context, ref, apps, saved),
    );
  }

  Future<void> _pick(
    BuildContext context,
    WidgetRef ref,
    List<UpiApp> apps,
    String? saved,
  ) async {
    final l10n = AppLocalizations.of(context);
    if (apps.isEmpty) {
      showFincySnack(ScaffoldMessenger.of(context), l10n.settingsScanAppNone);
      return;
    }
    final chosen = await showUpiAppPicker(context, apps, current: saved);
    if (chosen == null || !context.mounted) return;
    await runGuarded(
      context,
      () => ref.read(defaultUpiAppProvider.notifier).set(chosen),
    );
  }
}

/// Payment-app notification access: whether it is on, and a button to the
/// Android screen where the user switches it. The state is re-read on resume
/// by `ImportLifecycle`; opening the page reads it once too.
class PaymentNotificationsSection extends ConsumerStatefulWidget {
  const PaymentNotificationsSection({super.key});

  @override
  ConsumerState<PaymentNotificationsSection> createState() =>
      _PaymentNotificationsSectionState();
}

class _PaymentNotificationsSectionState
    extends ConsumerState<PaymentNotificationsSection> {
  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(notificationAccessProvider.notifier).sync(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final on = ref.watch(notificationAccessProvider) ?? false;
    return ProfileFrame(
      title: l10n.notifAccessTitle,
      bottom: FincyButton(
        label: l10n.settingsPaymentNotificationsOpen,
        onPressed: () =>
            ref.read(notificationAccessProvider.notifier).openSettings(),
      ),
      children: [
        const NotificationAccessCopy(),
        const SizedBox(height: Space.s16),
        Semantics(
          liveRegion: true,
          container: true,
          child: RowGroup(
            rows: [
              ListRow(
                icon: on
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_off_outlined,
                title: on
                    ? l10n.settingsPaymentNotificationsStatusOn
                    : l10n.settingsPaymentNotificationsStatusOff,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Your data: a missing payment (read the messages again, Android), a
/// statement to bring in, an export to take out, and adding by hand.
class ImportSection extends ConsumerWidget {
  const ImportSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final status = ref.watch(importControllerProvider);
    final running = status is ImportRunning || status is ImportRescanning;
    String progress(ImportProgress p) =>
        l10n.importProgress(p.scanned, p.parsed);
    final (String title, String? detail) = switch (status) {
      ImportIdle() => (l10n.importSectionIdle, null),
      ImportRunning(:final progress) => (
        l10n.importTitleRunning,
        l10n.importProgress(progress.scanned, progress.parsed),
      ),
      ImportRescanning(:final progress) => (
        l10n.importRescanTitle,
        l10n.importProgress(progress.scanned, progress.parsed),
      ),
      ImportDone(progress: final p) => (l10n.importTitleDone, progress(p)),
      ImportFailed() => (l10n.importFailedTitle, l10n.importFailedMessage),
      ImportPermissionMissing() => (
        l10n.importPermissionTitle,
        l10n.importPermissionMessage,
      ),
      ImportUnsupported() => (l10n.importSectionIos, null),
    };
    final android = status is! ImportUnsupported;
    return ProfileFrame(
      title: l10n.settingsYourData,
      // Pinned, so it is on screen at any text size.
      bottom: !android
          ? null
          : FincyButton(
              label: running ? l10n.importSectionRunning : l10n.importAgain,
              icon: running ? null : Icons.refresh_rounded,
              onPressed: running
                  ? null
                  : () => hardRefreshWithNote(context, ref),
            ),
      children: [
        if (android) ...[
          SilkPanel(
            child: Builder(
              builder: (context) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: Space.s48),
                  MediaQuery.withClampedTextScaling(
                    maxScaleFactor: FrameTokens.posterMaxScale,
                    child: Text(
                      l10n.importCardTitle,
                      style: FincyType.say34.copyWith(
                        color: context.fincyColors.text,
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.s8),
                  Text(
                    l10n.importSectionIntro,
                    style: FincyType.p.copyWith(
                      color: context.fincyColors.soft,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        Semantics(
          liveRegion: true,
          container: true,
          child: MorphSize(
            child: RowGroup(
              rows: [
                ListRow(
                  icon: switch (status) {
                    ImportFailed() ||
                    ImportPermissionMissing() => Icons.sync_problem_outlined,
                    ImportDone() => Icons.check_rounded,
                    _ => Icons.receipt_long_outlined,
                  },
                  title: title,
                  titleMaxLines: null,
                  subtitle: detail,
                  trailing: running
                      ? const SizedBox.square(
                          dimension: Space.s24,
                          child: CircularProgressIndicator(
                            strokeWidth: Sizes.spinnerStroke,
                          ),
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
        RowGroup(
          title: l10n.dataInOut,
          rows: [
            navRow(
              context,
              icon: Icons.picture_as_pdf_outlined,
              title: l10n.settingsStatement,
              subtitle: l10n.statementSettingsBody,
              route: Routes.statementImport,
            ),
            navRow(
              context,
              icon: Icons.ios_share,
              title: l10n.settingsExport,
              // The section id of SettingsSections.export.
              route: Routes.settingsOf('export'),
            ),
            navRow(
              context,
              icon: Icons.add_rounded,
              title: l10n.dataAddByHand,
              subtitle: l10n.settingsAddPaymentSub,
              route: Routes.add,
            ),
          ],
        ),
      ],
    );
  }
}

/// CSV export of the ledger.
class ExportSection extends ConsumerStatefulWidget {
  const ExportSection({super.key});

  @override
  ConsumerState<ExportSection> createState() => _ExportSectionState();
}

class _ExportSectionState extends ConsumerState<ExportSection> {
  bool _busy = false;
  bool _failed = false;

  Future<void> _export(List<LedgerEntry> entries) async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final engine = ref.read(engineProvider);
      final own = await ownDirections(entries, engine.groupDetail);
      final names = {
        for (final c in await engine.customCategories()) c.id: c.name,
      };
      await ref.read(csvSharerProvider)(
        ledgerCsv(entries, own: own, categoryNames: names),
      );
      if (mounted) setState(() => _busy = false);
    } on Object {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    // Premium (#66); an unconfirmed plan counts as Free, like Trends.
    if (!ref.watch(entitlementProvider).premium) {
      return ProfileFrame(
        title: l10n.settingsExport,
        children: [
          LockedCard(
            title: l10n.exportLockedTitle,
            benefit: l10n.exportLockedBenefit,
            onUnlock: () => context.push(Routes.paywall),
          ),
        ],
      );
    }
    return asyncFrame(
      context,
      ref,
      title: l10n.settingsExport,
      provider: ledgerProvider,
      builder: (entries) => ProfileFrame(
        title: l10n.settingsExport,
        bottom: FincyButton(
          label: _busy ? l10n.exportBusy : l10n.exportAction,
          icon: _busy ? null : Icons.ios_share,
          onPressed: _busy || entries.isEmpty ? null : () => _export(entries),
        ),
        children: [
          Text(
            l10n.exportIntro,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium!.copyWith(color: colors.text2),
          ),
          RowGroup(
            rows: [
              ListRow(
                icon: Icons.table_chart_outlined,
                title: l10n.exportCount(entries.length),
              ),
            ],
          ),
          Reveal(child: _failed ? _Note(l10n.exportFailed, error: true) : null),
        ],
      ),
    );
  }
}

/// A row that opens [url] in the browser, with a snack when that fails.
Widget aboutLink(
  BuildContext context,
  WidgetRef ref, {
  required IconData icon,
  required String title,
  required String url,
}) {
  final l10n = AppLocalizations.of(context);
  return ListRow(
    icon: icon,
    title: title,
    trailing: Icon(Icons.open_in_new, color: context.fincyColors.text3),
    onTap: () async {
      final messenger = ScaffoldMessenger.of(context);
      var ok = false;
      try {
        ok = await ref.read(urlOpenerProvider)(Uri.parse(url));
      } on Object {
        ok = false;
      }
      if (!ok) showFincySnack(messenger, l10n.aboutLinkFailed);
    },
  );
}

/// The About rows: terms, privacy policy, licences and help.
List<Widget> aboutRows(BuildContext context, WidgetRef ref) {
  final l10n = AppLocalizations.of(context);
  final colors = context.fincyColors;
  final version = ref.watch(appVersionProvider);
  return [
    ListRow(
      icon: Icons.gavel_outlined,
      title: l10n.aboutTerms,
      trailing: Icon(Icons.chevron_right, color: colors.text3),
      onTap: () => context.push(Routes.terms),
    ),
    aboutLink(
      context,
      ref,
      icon: Icons.privacy_tip_outlined,
      title: l10n.aboutPrivacyPolicy,
      url: FincyConfig.privacyUrl,
    ),
    ListRow(
      icon: Icons.description_outlined,
      title: l10n.aboutLicences,
      trailing: Icon(Icons.chevron_right, color: colors.text3),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => _ThemedLicences(version: version),
        ),
      ),
    ),
    navRow(
      context,
      icon: Icons.help_outline,
      title: l10n.helpTitle,
      route: Routes.help,
    ),
  ];
}

/// Flutter's licence page on the app's own background: it paints its list
/// and app bar with the card colour, which is a lighter grey than every other
/// screen.
class _ThemedLicences extends StatelessWidget {
  const _ThemedLicences({required this.version});

  final String version;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.fincyColors;
    return Theme(
      data: theme.copyWith(
        cardColor: colors.bg,
        scaffoldBackgroundColor: colors.bg,
        appBarTheme: theme.appBarTheme.copyWith(
          backgroundColor: colors.bg,
          surfaceTintColor: colors.bg,
          centerTitle: true,
        ),
      ),
      child: LicensePage(
        applicationName: 'Fincy',
        applicationVersion: version.isEmpty ? null : version,
      ),
    );
  }
}
