import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../app/user_name.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/app_tile.dart';
import '../../widgets/control_tap.dart';
import '../../widgets/fincy_icon_button.dart';
import '../inbox/inbox_store.dart';

/// The top of Home: the profile face and the user's name, then search and the
/// notifications bell with its count.
class HomeHeader extends ConsumerWidget {
  const HomeHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final name = ref.watch(userNameProvider);
    final unread = ref.watch(inboxUnreadProvider);
    return Padding(
      padding: const EdgeInsetsDirectional.only(
        start: Space.screen,
        end: Space.s8,
        top: Space.s8,
      ),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Semantics(
                button: true,
                label: l10n.homeAvatarLabel,
                excludeSemantics: true,
                onTap: () => context.push(Routes.profile),
                child: ControlTap(
                  key: const ValueKey('home-avatar'),
                  radius: Radii.pill,
                  onTap: () => context.push(Routes.profile),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: Space.minTarget,
                      minWidth: Space.minTarget,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (name.isEmpty)
                          FincyAppTile.icon(
                            Icons.person_outline_rounded,
                            color: colors.text,
                          )
                        else
                          FincyAppTile.face(
                            name,
                            background: colors.text,
                            color: colors.page,
                          ),
                        const SizedBox(width: Space.s12),
                        Flexible(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: FincyType.body.copyWith(color: colors.text),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          FincyIconButton(
            key: const ValueKey('home-search'),
            icon: Icons.search_rounded,
            label: l10n.homeSearchLabel,
            // The search box opens focused.
            onPressed: () => context.push(Routes.transactions, extra: true),
          ),
          FincyIconButton(
            key: const ValueKey('home-bell'),
            icon: Icons.notifications_none_rounded,
            label: unread == 0
                ? l10n.homeBellLabel
                : l10n.homeBellUnread(unread),
            badge: unread,
            onPressed: () => context.push(Routes.inbox),
          ),
        ],
      ),
    );
  }
}
