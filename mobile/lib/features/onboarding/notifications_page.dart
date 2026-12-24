import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/first_run_tokens.dart';
import '../../app/theme/tokens.dart';
import 'alert_sample.dart';
import 'sample_toast.dart';
import 'step_top.dart';
import '../../app/auth/auth_state.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/first_run_scaffold.dart';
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
    final colors = context.fincyColors;
    return FirstRunScaffold(
      top: const StepTop(OnboardingStep.notif),
      hero: FirstRunHero(title: l10n.notifTitle, subtitle: l10n.notifBody),
      body: [
        // A lock screen, drawn: the two kinds Fincy would show on it.
        ExcludeSemantics(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              l10n.notifSampleClock,
              style: FincyType.sized(
                FincyType.n60,
                FirstRunTokens.clock,
              ).copyWith(color: colors.text),
            ),
          ),
        ),
        ExcludeSemantics(
          child: Text(
            DateFormat(
              'EEEE, d MMMM',
              Localizations.localeOf(context).toString(),
            ).format(istDay(ref.watch(nowProvider))),
            textAlign: TextAlign.center,
            style: FincyType.s.copyWith(color: colors.soft),
          ),
        ),
        const SizedBox(height: Space.s16),
        const AlertSample(),
        SampleToast(title: l10n.notifPayments, body: l10n.notifPaymentsBody),
        SampleToast(title: l10n.notifSplit, body: l10n.notifSplitBody),
      ],
      actions: [
        FincyButton(
          label: l10n.notifAllow,
          busy: _busy && _asked,
          onPressed: _busy ? null : () => unawaited(_next(ask: true)),
        ),
        FincyButton(
          label: l10n.notifNotNow,
          kind: FincyButtonKind.text,
          busy: _busy && !_asked,
          onPressed: _busy ? null : () => unawaited(_next(ask: false)),
        ),
      ],
    );
  }
}
