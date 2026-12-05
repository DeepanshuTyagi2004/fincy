import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/glass_panel.dart';

/// Width of the sliding indicator (the prototype's `.ind`), capped by the slot.
const double _indicatorWidth = 62;
const double _barMinHeight = 72;
const double _fabSize = 56;
const int _slots = 5;
const int _plusSlot = 2;
const Duration _indicatorDuration = Duration(milliseconds: 520);

/// The floating glass bottom bar: four tabs, a sliding indicator and the
/// centre + button. [plusTurns] drives the + button's rotation (0.125 is the
/// 45 degree turn into a close button) so it follows the chooser.
class FincyNavBar extends StatelessWidget {
  const FincyNavBar({
    super.key,
    required this.currentIndex,
    required this.onTab,
    required this.onPlus,
    required this.plusTurns,
    required this.plusOpen,
  });

  final int currentIndex;
  final ValueChanged<int> onTab;
  final VoidCallback onPlus;
  final Animation<double> plusTurns;

  /// Whether the chooser is open: the + button reads as Close.
  final bool plusOpen;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final l10n = AppLocalizations.of(context);
    final reduced = MediaQuery.disableAnimationsOf(context);
    final tabs = [
      (Icons.home_rounded, l10n.tabHome),
      (Icons.bar_chart_rounded, l10n.tabInsights),
      (Icons.track_changes_rounded, l10n.tabBudgets),
      (Icons.call_split_rounded, l10n.tabSplits),
    ];
    // Tabs 0 and 1 sit left of the + slot, 2 and 3 right of it.
    int slotOf(int tab) => tab < _plusSlot ? tab : tab + 1;
    int tabOf(int slot) => slot < _plusSlot ? slot : slot - 1;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Space.s16,
        Space.s8,
        Space.s16,
        Space.s16,
      ),
      child: GlassPanel(
        radius: Radii.pill,
        fill: colors.navGlass,
        child: LayoutBuilder(
          builder: (context, box) {
            final slot = (box.maxWidth - 2 * Space.s4) / _slots;
            final width = slot < _indicatorWidth ? slot : _indicatorWidth;
            return Stack(
              children: [
                AnimatedPositioned(
                  key: const ValueKey('nav-indicator'),
                  duration: reduced ? Duration.zero : _indicatorDuration,
                  curve: FincyCurves.overshoot,
                  top: Space.s8,
                  bottom: Space.s8,
                  left:
                      Space.s4 +
                      slotOf(currentIndex) * slot +
                      (slot - width) / 2,
                  width: width,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.glass,
                      borderRadius: BorderRadius.circular(Radii.pill),
                      border: Border.all(color: colors.glassLine),
                    ),
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: _barMinHeight),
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
                                    icon: tabs[tabOf(slotIndex)].$1,
                                    label: tabs[tabOf(slotIndex)].$2,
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
          constraints: const BoxConstraints(minHeight: _fabSize),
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
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.accent,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: colors.accent.withValues(alpha: .45),
                    blurRadius: Space.s24,
                    offset: const Offset(0, Space.s8),
                  ),
                ],
              ),
              child: SizedBox.square(
                dimension: _fabSize,
                child: Icon(Icons.add_rounded, color: colors.onAccent),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
