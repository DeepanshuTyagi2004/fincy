import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../app/theme/control_tokens.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/tokens.dart';
import 'control_tap.dart';
import 'fincy_badge.dart';

/// The thin line drawing of [icon] the picks use (c-nav, c-iconbtn), or
/// [icon] itself when there is none.
IconData thinIcon(IconData icon) => _thin[icon] ?? icon;

final Map<IconData, IconData> _thin = {
  Icons.search: CupertinoIcons.search,
  Icons.search_rounded: CupertinoIcons.search,
  Icons.notifications_none: CupertinoIcons.bell,
  Icons.notifications_none_rounded: CupertinoIcons.bell,
  Icons.notifications_outlined: CupertinoIcons.bell,
  Icons.more_horiz: CupertinoIcons.ellipsis,
  Icons.more_horiz_rounded: CupertinoIcons.ellipsis,
  Icons.close: CupertinoIcons.xmark,
  Icons.close_rounded: CupertinoIcons.xmark,
  Icons.edit_outlined: CupertinoIcons.pencil,
  Icons.ios_share: CupertinoIcons.share,
  Icons.share_outlined: CupertinoIcons.share,
  Icons.photo_camera_outlined: CupertinoIcons.camera,
  Icons.camera_alt_outlined: CupertinoIcons.camera,
  Icons.filter_list: CupertinoIcons.line_horizontal_3_decrease,
  Icons.filter_list_rounded: CupertinoIcons.line_horizontal_3_decrease,
  Icons.file_download_outlined: CupertinoIcons.arrow_down_to_line,
  Icons.download_rounded: CupertinoIcons.arrow_down_to_line,
  Icons.add: CupertinoIcons.add,
  Icons.add_rounded: CupertinoIcons.add,
  Icons.chevron_left_rounded: CupertinoIcons.chevron_back,
};

/// A bare icon in a 48 dp target. [label] is what a screen reader says and the
/// long-press tooltip; [badge] puts a count on the corner.
class FincyIconButton extends StatelessWidget {
  const FincyIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.badge = 0,
    this.badgeLabel,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final int badge;

  /// What the badge means, read after [label] ("3 new").
  final String? badgeLabel;

  /// The icon's colour; the ink when null.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      value: badge > 0 ? badgeLabel ?? '$badge' : null,
      excludeSemantics: true,
      onTap: onPressed,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: ControlTap(
          onTap: onPressed,
          dim: onPressed == null,
          radius: Radii.pill,
          child: SizedBox.square(
            dimension: Space.minTarget,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  thinIcon(icon),
                  size: ControlTokens.icon,
                  color: color ?? colors.text,
                ),
                if (badge > 0)
                  PositionedDirectional(
                    top: 0,
                    end: 0,
                    child: FincyBadge(badge),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
