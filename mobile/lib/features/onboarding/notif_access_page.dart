import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/auth/auth_state.dart';
import '../../app/notification_ingest.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/first_run_tokens.dart';
import '../../app/theme/rings_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/first_run_scaffold.dart';
import '../../widgets/rings.dart';
import 'onboarding_flow.dart';
import 'sms_disclosure_page.dart' show DisclosurePoint;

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
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    return FirstRunScaffold(
      hero: FirstRunHero(
        title: l10n.notifAccessTitle,
        titleStyle: text.headlineMedium,
        rings: Rings(
          animate: ref.watch(ambientMotionProvider),
          size: FirstRunTokens.smsRings,
          ringCount: RingTokens.minCount,
          center: const FirstRunDisc(
            icon: Icons.notifications_active_outlined,
            diameter: FirstRunTokens.discSms,
          ),
          satellites: [
            firstRunSatellite(
              FirstRunTokens.chipAngles[0],
              l10n.notifAccessChipPay,
              teal: true,
              ring: 2,
            ),
            firstRunSatellite(
              FirstRunTokens.chipAngles[1],
              l10n.notifAccessChipBank,
              ring: 2,
            ),
            firstRunSatellite(
              FirstRunTokens.chipAngles[2],
              l10n.disclosureChipOtp,
              ring: 2,
            ),
            firstRunSatellite(
              FirstRunTokens.chipAngles[3],
              l10n.disclosureChipChats,
              teal: true,
              ring: 2,
            ),
          ],
        ),
      ),
      body: [
        DisclosurePoint(
          Icons.check_circle_outline,
          l10n.notifAccessReadsHead,
          l10n.notifAccessReads(l10n.notifAccessApps),
          colors.accent,
        ),
        DisclosurePoint(
          Icons.block,
          l10n.notifAccessNeverHead,
          l10n.notifAccessIgnores,
          colors.text2,
        ),
        FincyCard(
          radius: Radii.tile,
          padding: FincyCard.inset,
          child: Text(
            l10n.notifAccessStays,
            style: text.bodySmall!.copyWith(color: colors.text2),
          ),
        ),
        if (_opened) ...[
          const SizedBox(height: Space.s12),
          FirstRunText(l10n.notifAccessOpenNote, liveRegion: true),
        ],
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
