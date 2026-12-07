import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/auth/auth_state.dart';
import '../../app/providers.dart';
import '../../app/theme/first_run_tokens.dart';
import '../../app/theme/rings_tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/first_run_scaffold.dart';
import '../../widgets/rings.dart';
import 'notification_permission.dart';
import 'onboarding_flow.dart';

/// Asks for notifications after saying what they are for. Either answer moves
/// on: nothing in the app needs the permission.
class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key});

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> {
  bool _busy = false;

  /// Which button was pressed: it shows the spinner.
  bool _asked = false;

  Future<void> _next({required bool ask}) async {
    setState(() {
      _busy = true;
      _asked = ask;
    });
    if (ask) await ref.read(notificationPermissionProvider).request();
    await ref.read(onboardingFlowProvider).advance(OnboardingStep.notif);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FirstRunScaffold(
      hero: FirstRunHero(
        title: l10n.notifTitle,
        subtitle: l10n.notifBody,
        rings: Rings(
          animate: ref.watch(ambientMotionProvider),
          size: FirstRunTokens.notifRings,
          ringCount: RingTokens.minCount,
          center: const FirstRunDisc(
            icon: Icons.notifications_none,
            diameter: FirstRunTokens.discNotif,
          ),
          satellites: [
            firstRunSatellite(
              FirstRunTokens.pairAngles[0],
              l10n.notifChipSplit,
              teal: true,
            ),
            firstRunSatellite(FirstRunTokens.pairAngles[1], l10n.notifUnusual),
          ],
        ),
      ),
      body: [
        FirstRunRow(
          icon: Icons.group_outlined,
          title: l10n.notifSplit,
          body: l10n.notifSplitBody,
        ),
        FirstRunRow(
          icon: Icons.warning_amber_outlined,
          title: l10n.notifUnusual,
          body: l10n.notifUnusualBody,
        ),
      ],
      actions: [
        FincyButton(
          label: l10n.notifAllow,
          busy: _busy && _asked,
          onPressed: _busy ? null : () => unawaited(_next(ask: true)),
        ),
        FincyButton(
          label: l10n.notifNotNow,
          kind: FincyButtonKind.secondary,
          busy: _busy && !_asked,
          onPressed: _busy ? null : () => unawaited(_next(ask: false)),
        ),
      ],
    );
  }
}
