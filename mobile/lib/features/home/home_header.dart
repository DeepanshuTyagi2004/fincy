import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/user_name.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/orb_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/orb.dart';
import '../inbox/inbox_store.dart';
import 'ripple_pulse.dart';

/// The top of Home (prototype): the profile orb, the greeting and the user's
/// name on the left, search and the inbox bell on the right. The orb pulses
/// first when the money ripple starts.
class HomeHeader extends ConsumerWidget {
  const HomeHeader({super.key, required this.greeting});

  final String greeting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    final name = ref.watch(userNameProvider);
    final unread = ref.watch(inboxUnreadProvider);
    final ambient = ref.watch(ambientMotionProvider);
    return Row(
      children: [
        Semantics(
          button: true,
          label: l10n.homeAvatarLabel,
          excludeSemantics: true,
          child: InkResponse(
            key: const ValueKey('home-avatar'),
            onTap: () => context.push(Routes.profile),
            radius: Space.minTarget / 2,
            child: SizedBox.square(
              dimension: Space.minTarget,
              child: Center(
                child: RipplePulse(
                  step: RippleStep.orb,
                  builder: (context, lit) => MediaQuery(
                    // A still orb unless ambient motion runs.
                    data: MediaQuery.of(context).copyWith(
                      disableAnimations:
                          MediaQuery.disableAnimationsOf(context) || !ambient,
                    ),
                    child: Orb(
                      id: 'me',
                      size: Sizes.avatar,
                      hue: OrbTokens.meHue,
                      state: lit ? OrbState.pay : OrbState.calm,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: Space.s12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                greeting,
                style: text.bodySmall!.copyWith(color: colors.text2),
              ),
              if (name.isNotEmpty) Text(name, style: text.titleLarge),
            ],
          ),
        ),
        _HeaderButton(
          key: const ValueKey('home-search'),
          label: l10n.homeSearchLabel,
          icon: Icons.search_rounded,
          // The search box opens focused.
          onPressed: () => context.push(Routes.transactions, extra: true),
        ),
        const SizedBox(width: Space.s8),
        _HeaderButton(
          key: const ValueKey('home-bell'),
          label: unread == 0 ? l10n.homeBellLabel : l10n.homeBellUnread(unread),
          icon: Icons.notifications_none_rounded,
          badge: unread > 0,
          onPressed: () => context.push(Routes.inbox),
        ),
      ],
    );
  }
}

/// A round glass icon button with an optional unread dot.
class _HeaderButton extends StatelessWidget {
  const _HeaderButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.badge = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool badge;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: colors.glass,
        shape: CircleBorder(side: BorderSide(color: colors.glassLine)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox.square(
            dimension: Space.minTarget,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(icon, color: colors.text),
                if (badge)
                  Positioned(
                    top: Space.s12,
                    right: Space.s12,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.accent,
                        shape: BoxShape.circle,
                      ),
                      child: const SizedBox.square(dimension: Sizes.badgeDot),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
