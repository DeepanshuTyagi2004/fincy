import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/fincy_type.dart';
import 'sample_toast.dart';
import 'step_top.dart';
import '../../app/auth/auth_state.dart';
import '../../app/notification_ingest.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/first_run_scaffold.dart';
import '../../widgets/reveal.dart';
import 'notification_access_copy.dart';
import 'onboarding_flow.dart';

/// The disclosure that comes before Android's Notification access screen
/// (`GOOGLE_PLAY_COMPLIANCE.md` §3). "Allow notification access" only opens
/// that system screen; the user switches Fincy on there and comes back, and the
/// resume check moves the flow on. "Not now" leaves a usable app. Android only
/// (the flow skips it on iPhone).
class NotifAccessPage extends ConsumerStatefulWidget {
  const NotifAccessPage({super.key, required this.step});

  final OnboardingStep step;

  @override
  ConsumerState<NotifAccessPage> createState() => _NotifAccessPageState();
}

class _NotifAccessPageState extends ConsumerState<NotifAccessPage> {
  bool _opened = false;

  @override
  void initState() {
    super.initState();
    // Resumed onboarding with access already on: no change will fire the
    // listener, so look once after the first frame (or sync, which will).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final access = ref.read(notificationAccessProvider.notifier);
      if (ref.read(notificationAccessProvider) == true) {
        unawaited(_next());
      } else {
        unawaited(access.sync());
      }
    });
  }

  Future<void> _next() => ref.read(onboardingFlowProvider).advance(widget.step);

  Future<void> _allow() async {
    setState(() => _opened = true);
    await ref.read(notificationAccessProvider.notifier).openSettings();
  }

  @override
  Widget build(BuildContext context) {
    // Switched on in the system screen: the resume check sees it and moves on.
    ref.listen(notificationAccessProvider, (_, on) {
      if (on == true) unawaited(_next());
    });
    final l10n = AppLocalizations.of(context);
    const ink = FirstRunSilkCard.ink;
    return FirstRunScaffold(
      top: StepTop(widget.step),
      hero: FirstRunSilkCard(
        children: [
          ExcludeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.emailSampleLabel,
                  style: FincyType.s.copyWith(color: FirstRunSilkCard.soft),
                ),
                SampleToast(
                  onSilk: ink,
                  title: l10n.notifSampleApp1,
                  body: l10n.notifSample1,
                ),
                SampleToast(
                  onSilk: ink,
                  title: l10n.notifSampleApp2,
                  body: l10n.notifSample2,
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.s16),
          FirstRunHero(title: l10n.notifAccessTitle, color: ink),
        ],
      ),
      body: [
        const NotificationAccessCopy(),
        Reveal(
          child: _opened
              ? Padding(
                  padding: const EdgeInsets.only(top: Space.s12),
                  child: FirstRunText(
                    l10n.notifAccessOpenNote,
                    liveRegion: true,
                  ),
                )
              : null,
        ),
      ],
      actions: [
        FincyButton(label: l10n.notifAccessAllow, onPressed: _allow),
        FincyButton(
          label: l10n.notifAccessNotNow,
          kind: FincyButtonKind.text,
          onPressed: _next,
        ),
      ],
    );
  }
}
