import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_card.dart';

/// The icon of each tab, by branch index.
const tabIcons = [
  Icons.home_rounded,
  Icons.bar_chart_rounded,
  Icons.track_changes_rounded,
  Icons.call_split_rounded,
];

/// The label of each tab, by branch index.
List<String> tabLabels(AppLocalizations l10n) => [
  l10n.tabHome,
  l10n.tabInsights,
  l10n.tabBudgets,
  l10n.tabSplits,
];

const int _slots = 5;
const int _plusSlot = 2;

/// The floating glass bottom bar: four tabs, a sliding indicator and the
/// centre + button. [plusTurns] drives the + button's rotation (0.125 is the
/// 45 degree turn into a close button) so it follows the chooser.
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
    final reduced = MediaQuery.disableAnimationsOf(context);
    final labels = tabLabels(l10n);
    // Positions 0 and 1 sit left of the + slot, 2 and 3 right of it; the
    // branch at each position comes from [order].
    int slotOf(int tab) {
      final position = order.indexOf(tab);
      return position < _plusSlot ? position : position + 1;
    }

    int tabOf(int slot) => order[slot < _plusSlot ? slot : slot - 1];

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Space.s16,
        Space.s8,
        Space.s16,
        Space.s16,
      ),
      child: FincyCard(
        radius: Radii.pill,
        child: LayoutBuilder(
          builder: (context, box) {
            // Space.s4 inset on each side of the track.
            final slot = (box.maxWidth - Space.s8) / _slots;
            final width = slot < Sizes.navIndicatorWidth
                ? slot
                : Sizes.navIndicatorWidth;
            return Stack(
              children: [
                AnimatedPositioned(
                  key: const ValueKey('nav-indicator'),
                  duration: reduced ? Duration.zero : FincyDurations.indicator,
                  curve: FincyCurves.overshoot,
                  top: Space.s8,
                  bottom: Space.s8,
                  left:
                      Space.s4 +
                      slotOf(currentIndex) * slot +
                      (slot - width) / 2,
                  width: width,
                  child: const FincyCard(
                    radius: Radii.pill,
                    selected: true,
                    child: SizedBox.expand(),
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: Sizes.navBarMinHeight,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.s4),
                    child: Row(
                      children: [
                        for (var slotIndex = 0; slotIndex < _slots; slotIndex++)
                          Expanded(
                            child: slotIndex == _plusSlot
                                ? _PlusButton(
                                    turns: plusTurns,
                                    open: plusOpen,
                                    onTap: onPlus,
                                  )
                                : _NavItem(
                                    tab: tabOf(slotIndex),
                                    icon: tabIcons[tabOf(slotIndex)],
                                    label: labels[tabOf(slotIndex)],
                                    selected: currentIndex == tabOf(slotIndex),
                                    onTap: onTab,
                                  ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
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
    final color = selected ? colors.text : colors.text3;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('nav-tab-$tab'),
        behavior: HitTestBehavior.opaque,
        onTap: () => onTap(tab),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Sizes.navItemMinHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.s8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: color, size: Space.s24),
                // Scales down at large text sizes rather than overflow.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: Theme.of(
                      context,
                    ).textTheme.labelSmall!.copyWith(color: color),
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
    // heightFactor: the bar sizes to its tallest item, not the screen.
    return Center(
      heightFactor: 1,
      child: Semantics(
        button: true,
        label: open ? l10n.navClose : l10n.navNew,
        excludeSemantics: true,
        child: GestureDetector(
          key: const ValueKey('nav-plus'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: RotationTransition(
            turns: turns,
            child: FincyCard(
              radius: Radii.pill,
              style: colors.litButton,
              child: SizedBox.square(
                dimension: Sizes.fab,
                child: Icon(Icons.add_rounded, color: colors.onAccent),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
