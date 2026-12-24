import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/frame_tokens.dart';
import '../../app/tab_order.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_icon_button.dart';
import '../../widgets/list_row.dart';
import '../../widgets/silk_panel.dart';
import '../shell/fincy_nav_bar.dart' show tabIcons, tabLabels;
import 'profile_frame.dart';

/// Settings › Tab order (#181): move the four bottom tabs up and down. A change
/// applies at once; the first tab is where the app opens.
class TabOrderPage extends ConsumerWidget {
  const TabOrderPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final order = ref.watch(tabOrderProvider);
    final labels = tabLabels(l10n);
    final notifier = ref.read(tabOrderProvider.notifier);
    void move(int from, int to) {
      final next = List.of(order);
      next.insert(to, next.removeAt(from));
      runGuarded(context, () => notifier.set(next));
    }

    return ProfileFrame(
      title: l10n.settingsTabOrder,
      children: [
        SilkPanel(
          child: Builder(
            builder: (context) {
              final ink = context.fincyColors.text;
              final soft = context.fincyColors.soft;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.tabOrderOpensOn,
                    style: FincyType.body.copyWith(color: ink),
                  ),
                  MediaQuery.withClampedTextScaling(
                    maxScaleFactor: FrameTokens.posterMaxScale,
                    child: Text(
                      labels[order.first],
                      style: FincyType.say48.copyWith(color: ink),
                    ),
                  ),
                  Text(
                    [
                      l10n.tabOrderLineHome,
                      l10n.tabOrderLineInsights,
                      l10n.tabOrderLineBudgets,
                      l10n.tabOrderLineSplits,
                    ][order.first],
                    style: FincyType.p.copyWith(color: soft),
                  ),
                  const SizedBox(height: Space.s16),
                  Divider(height: 1, color: context.fincyColors.line),
                  const SizedBox(height: Space.s12),
                  // A picture of the bottom bar; the rows below say the order.
                  ExcludeSemantics(
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: FrameTokens.posterMaxScale,
                      child: Row(
                        children: [
                          for (final tab in order)
                            Expanded(
                              child: Column(
                                children: [
                                  Icon(
                                    tabIcons[tab],
                                    color: tab == order.first ? ink : soft,
                                  ),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      labels[tab],
                                      style: FincyType.s.copyWith(
                                        color: tab == order.first ? ink : soft,
                                      ),
                                    ),
                                  ),
                                ],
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
        const SizedBox(height: Space.s12),
        Text(
          l10n.tabOrderHint,
          style: FincyType.p.copyWith(color: context.fincyColors.soft),
        ),
        RowGroup(
          rows: [
            for (var i = 0; i < order.length; i++)
              Row(
                key: ValueKey('tab-order-${order[i]}'),
                children: [
                  Expanded(
                    child: ListRow(
                      icon: tabIcons[order[i]],
                      title: labels[order[i]],
                    ),
                  ),
                  FincyIconButton(
                    icon: Icons.keyboard_arrow_up_rounded,
                    label: l10n.tabOrderMoveUp(labels[order[i]]),
                    onPressed: i == 0 ? null : () => move(i, i - 1),
                  ),
                  FincyIconButton(
                    icon: Icons.keyboard_arrow_down_rounded,
                    label: l10n.tabOrderMoveDown(labels[order[i]]),
                    onPressed: i == order.length - 1
                        ? null
                        : () => move(i, i + 1),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: Space.s16),
        FincyButton(
          key: const ValueKey('tab-order-reset'),
          label: l10n.tabOrderReset,
          kind: FincyButtonKind.outline,
          onPressed: () => runGuarded(context, notifier.reset),
        ),
      ],
    );
  }
}
