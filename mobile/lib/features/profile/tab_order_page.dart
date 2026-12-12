import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/tab_order.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/list_row.dart';
import '../shell/fincy_nav_bar.dart' show tabIcons, tabLabels;
import 'profile_frame.dart';

/// Settings › Tab order (#181): drag the four bottom tabs into the order you
/// want. A change applies at once; the first tab is where the app opens.
class TabOrderPage extends ConsumerWidget {
  const TabOrderPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final order = ref.watch(tabOrderProvider);
    final labels = tabLabels(l10n);
    final notifier = ref.read(tabOrderProvider.notifier);
    return ProfileFrame(
      title: l10n.settingsTabOrder,
      children: [
        Text(
          l10n.tabOrderHint,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium!.copyWith(color: colors.text2),
        ),
        const SizedBox(height: Space.s16),
        FincyCard(
          padding: const EdgeInsets.symmetric(horizontal: LitTokens.padX),
          child: ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorder: (from, to) {
              // `to` counts the row being moved when it goes further down.
              final next = List.of(order);
              next.insert(to > from ? to - 1 : to, next.removeAt(from));
              runGuarded(context, () => notifier.set(next));
            },
            children: [
              for (var i = 0; i < order.length; i++)
                // Holding anywhere on the row starts the drag; the handle
                // drags at once.
                ReorderableDelayedDragStartListener(
                  key: ValueKey('tab-order-${order[i]}'),
                  index: i,
                  child: Column(
                    children: [
                      if (i > 0) Divider(height: 1, color: colors.line),
                      ListRow(
                        icon: tabIcons[order[i]],
                        title: labels[order[i]],
                        trailing: ReorderableDragStartListener(
                          index: i,
                          child: Semantics(
                            label: l10n.tabOrderDragTooltip(labels[order[i]]),
                            child: SizedBox.square(
                              dimension: Space.minTarget,
                              child: Icon(
                                Icons.drag_handle_rounded,
                                color: colors.text3,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: Space.s16),
        FincyButton(
          key: const ValueKey('tab-order-reset'),
          label: l10n.tabOrderReset,
          kind: FincyButtonKind.secondary,
          onPressed: () => runGuarded(context, notifier.reset),
        ),
      ],
    );
  }
}
