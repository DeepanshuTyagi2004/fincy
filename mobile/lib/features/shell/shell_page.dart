import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/mask_amounts.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/scan_to_pay.dart';
import '../../app/tab_order.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/tokens.dart';
import '../../widgets/fincy_scaffold.dart';
import '../splits/split_drawer.dart';
import '../splits/split_form.dart' show SplitNewArgs;
import '../transaction/swipe_to_split.dart' show splitArgsFor;
import 'chooser.dart';
import 'fincy_nav_bar.dart';

/// The frame around the four tabs: the tab container, the floating nav bar
/// and the + chooser with its scrim. Only the nav bar sits above the scrim, so
/// tapping a tab closes the chooser and switches in one tap.
class ShellPage extends ConsumerStatefulWidget {
  const ShellPage({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<ShellPage> createState() => _ShellPageState();
}

class _ShellPageState extends ConsumerState<ShellPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _chooser = AnimationController(
    vsync: this,
    duration: FincyDurations.chooserOpen,
    reverseDuration: FincyDurations.chooserClose,
  );
  // Created once: a CurvedAnimation listens to its parent for as long as it
  // lives, so building one per frame would pile up listeners.
  late final CurvedAnimation _scrimFade = CurvedAnimation(
    parent: _chooser,
    curve: FincyCurves.standard,
  );
  late final CurvedAnimation _plusCurve = CurvedAnimation(
    parent: _chooser,
    curve: FincyCurves.overshoot,
  );
  late final Animation<double> _plusTurns = Tween<double>(
    begin: 0,
    end: FincyMotion.plusCloseTurns,
  ).animate(_plusCurve);
  bool _open = false;

  @override
  void dispose() {
    _scrimFade.dispose();
    _plusCurve.dispose();
    _chooser.dispose();
    super.dispose();
  }

  void _setOpen(bool open) {
    if (open == _open) return;
    setState(() => _open = open);
    if (MediaQuery.disableAnimationsOf(context)) {
      _chooser.value = open ? 1 : 0;
    } else if (open) {
      _chooser.forward();
    } else {
      _chooser.reverse();
    }
  }

  /// [index] is a branch index, whatever position the tab is shown at.
  void _goTab(int index) {
    _setOpen(false);
    widget.navigationShell.goBranch(
      index,
      initialLocation: index == widget.navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final index = widget.navigationShell.currentIndex;
    // No payments listed until the ledger is settled and read.
    final recents = ref.watch(recentDebitsProvider).value ?? const [];
    // Home's "Hide amounts" also covers the chooser while it lies over Home.
    final masked =
        tabBranchPaths[index] == Routes.home && ref.watch(maskAmountsProvider);
    final scanOn =
        ref.watch(scanToPayAvailableProvider) && ref.watch(scanToPayProvider);

    return PopScope(
      canPop: !_open,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _setOpen(false);
      },
      child: FincyScaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            // The router builds the tab container (fade-through) around the
            // branch navigators.
            // Hidden from screen readers while the chooser covers it.
            ExcludeSemantics(excluding: _open, child: widget.navigationShell),
            AnimatedBuilder(
              animation: _chooser,
              builder: (context, _) {
                if (!_open && _chooser.isDismissed) {
                  return const SizedBox.shrink();
                }
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    FadeTransition(
                      opacity: _scrimFade,
                      child: GestureDetector(
                        key: const ValueKey('chooser-scrim'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _setOpen(false),
                        child: ColoredBox(
                          color: colors.ink.withValues(alpha: Opacities.scrim),
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        // Sits on top of the nav bar, never behind it: the
                        // content inset is the nav's height plus the home
                        // indicator.
                        padding: EdgeInsets.fromLTRB(
                          Space.s16,
                          Space.s16,
                          Space.s16,
                          FincyContentInset.of(context),
                        ),
                        child: SingleChildScrollView(
                          reverse: true,
                          child: AmountMask(
                            masked: masked,
                            child: Chooser(
                              animation: _chooser,
                              recents: recents,
                              onChip: (entry) {
                                _setOpen(false);
                                showSplitDrawer(
                                  context,
                                  splitArgsFor(context, entry),
                                );
                              },
                              onSplit: () {
                                _setOpen(false);
                                showSplitDrawer(context, const SplitNewArgs());
                              },
                              onAddExpense: () {
                                _setOpen(false);
                                context.push(Routes.add);
                              },
                              onAddReceived: () {
                                _setOpen(false);
                                context.push('${Routes.add}?dir=in');
                              },
                              onImport: () {
                                _setOpen(false);
                                context.push(Routes.statementImport);
                              },
                              onClose: () => _setOpen(false),
                              onScan: scanOn
                                  ? () {
                                      _setOpen(false);
                                      context.push(Routes.scan);
                                    }
                                  : null,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
        bottomNav: FincyNavBar(
          currentIndex: index,
          order: ref.watch(tabOrderProvider),
          onTab: _goTab,
          onPlus: () => _setOpen(!_open),
          plusTurns: _plusTurns,
          plusOpen: _open,
        ),
      ),
    );
  }
}
