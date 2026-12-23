import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/control_tokens.dart';
import '../../app/theme/frame_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';

/// The icon of each tab, by branch index.
const tabIcons = [
  Icons.home_outlined,
  Icons.bar_chart_rounded,
  Icons.track_changes_rounded,
  Icons.people_outline_rounded,
];

/// The label of each tab, by branch index.
List<String> tabLabels(AppLocalizations l10n) => [
  l10n.tabHome,
  l10n.tabInsights,
  l10n.tabBudgets,
  l10n.tabSplits,
];

/// The bottom bar: the four tabs joined in one pill, a short line under the
/// one on show, and the round + button on its own beside it. The page fades
/// into the bar from above. [plusTurns] drives the + button's rotation (0.125
/// is the 45 degree turn into a close button) so it follows the chooser.
class FincyNavBar extends StatelessWidget {
  const FincyNavBar({
    super.key,
    required this.currentIndex,
    required this.order,
    required this.onTab,
    required this.onPlus,
    required this.plusTurns,
    required this.plusOpen,
  });

  /// The branch index of the tab on show.
  final int currentIndex;

  /// The branch shown at each tab position, left to right (Settings, #181).
  final List<int> order;

  /// Called with a branch index.
  final ValueChanged<int> onTab;
  final VoidCallback onPlus;
  final Animation<double> plusTurns;

  /// Whether the chooser is open: the + button reads as Close.
  final bool plusOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final labels = tabLabels(l10n);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colors.page.withValues(alpha: 0), colors.page],
          stops: const [0, FrameTokens.navFade],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          Space.screen,
          Space.s12,
          Space.screen,
          Space.s12,
        ),
        child: Row(
          children: [
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.press,
                  borderRadius: BorderRadius.circular(Radii.pill),
                ),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final slot = box.maxWidth / order.length;
                    return Stack(
                      children: [
                        Row(
                          children: [
                            for (final tab in order)
                              Expanded(
                                child: _NavItem(
                                  tab: tab,
                                  icon: tabIcons[tab],
                                  label: labels[tab],
                                  selected: currentIndex == tab,
                                  onTap: onTab,
                                ),
                              ),
                          ],
                        ),
                        AnimatedPositioned(
                          key: const ValueKey('nav-indicator'),
                          duration: reduced
                              ? Duration.zero
                              : FincyDurations.indicator,
                          curve: FincyCurves.overshoot,
                          bottom: FrameTokens.navLineBottom,
                          left:
                              order.indexOf(currentIndex) * slot +
                              (slot - FrameTokens.navLineWidth) / 2,
                          width: FrameTokens.navLineWidth,
                          height: FrameTokens.navLineHeight,
                          child: IgnorePointer(
                            child: ColoredBox(color: colors.text),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
            const SizedBox(width: FrameTokens.navGap),
            _PlusButton(turns: plusTurns, open: plusOpen, onTap: onPlus),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.tab,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final int tab;
  final IconData icon;
  final String label;
  final bool selected;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: () => onTap(tab),
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: GestureDetector(
          key: ValueKey('nav-tab-$tab'),
          behavior: HitTestBehavior.opaque,
          onTap: () => onTap(tab),
          child: SizedBox(
            height: FrameTokens.navHeight,
            child: Icon(
              icon,
              color: selected ? colors.text : colors.soft,
              size: ControlTokens.icon,
            ),
          ),
        ),
      ),
    );
  }
}

class _PlusButton extends StatelessWidget {
  const _PlusButton({
    required this.turns,
    required this.open,
    required this.onTap,
  });

  final Animation<double> turns;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: open ? l10n.navClose : l10n.navNew,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        key: const ValueKey('nav-plus'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: RotationTransition(
          turns: turns,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.text,
              shape: BoxShape.circle,
            ),
            child: SizedBox.square(
              dimension: Sizes.fab,
              child: Icon(Icons.add_rounded, color: colors.page),
            ),
          ),
        ),
      ),
    );
  }
}
