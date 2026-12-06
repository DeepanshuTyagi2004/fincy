import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/auth/auth_state.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import 'notification_permission.dart';
import 'onboarding_flow.dart';
import 'onboarding_layout.dart';

/// Asks for notifications after saying what they are for. Either answer moves
/// on: nothing in the app needs the permission.
class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key});

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> {
  bool _busy = false;

  Future<void> _next({required bool ask}) async {
    setState(() => _busy = true);
    if (ask) await ref.read(notificationPermissionProvider).request();
    await ref.read(onboardingFlowProvider).advance(OnboardingStep.notif);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    Widget point(IconData icon, String title, String body) => Padding(
      padding: const EdgeInsets.only(bottom: Space.s16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Icon(icon, size: Sizes.tileIcon, color: colors.accent),
          ),
          const SizedBox(width: Space.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.titleMedium),
                Text(
                  body,
                  style: text.bodyMedium!.copyWith(color: colors.text2),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return OnboardingLayout(
      title: l10n.notifTitle,
      content: [
        OnboardingText(l10n.notifBody),
        const SizedBox(height: Space.s16),
        point(Icons.group_outlined, l10n.notifSplit, l10n.notifSplitBody),
        point(
          Icons.warning_amber_outlined,
          l10n.notifUnusual,
          l10n.notifUnusualBody,
        ),
      ],
      actions: [
        FincyButton(
          label: l10n.notifAllow,
          onPressed: _busy ? null : () => unawaited(_next(ask: true)),
        ),
        FincyButton(
          label: l10n.notifNotNow,
          kind: FincyButtonKind.secondary,
          onPressed: _busy ? null : () => unawaited(_next(ask: false)),
        ),
      ],
    );
  }
}
