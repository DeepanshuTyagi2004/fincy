import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../../app/format.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../splits/split_drawer.dart';
import '../splits/split_form.dart' show SplitNewArgs;
import '../splits/splits_repository.dart';
import 'entry_display.dart';

/// Whether a payment can be split by swiping it (#176): a debit that counts,
/// is not a transfer, is not in a linked group and is not split yet (a split
/// payment opens its split on tap instead).
bool canSwipeToSplit(LedgerEntry entry) =>
    entry.direction == Direction.debit &&
    !entry.excluded &&
    entry.ledgerClass != LedgerClass.transfer &&
    entry.groupStatus == null &&
    entry.splitId == null;

/// Opens the split drawer for a payment that is not split yet, with its bank
/// amount, payee and day.
void startSplit(BuildContext context, LedgerEntry entry) => showSplitDrawer(
  context,
  SplitNewArgs(
    paise: entry.paidAmount.value,
    note: entry.payeeLabelText(AppLocalizations.of(context)),
    txnId: entry.id,
    occurredOn: istDay(entry.occurredAt),
  ),
);

/// What a tap on a split payment (or its "Your share" line) opens. For now the
/// drawer in edit mode; the split detail sheet replaces this one call.
Future<void> openSplitOf(
  BuildContext context,
  LedgerEntry entry,
  SplitsRepository repository,
) async {
  final expense = await repository.expense(entry.splitId!);
  if (!context.mounted) return;
  await showSplitDrawer(
    context,
    SplitNewArgs(
      paise: expense.paise,
      note: expense.note,
      txnId: entry.id,
      occurredOn: istDay(entry.occurredAt),
    ),
    editing: expense,
  );
}

/// Swipe a row left to reveal a "Split" panel; past [commitFraction] of the
/// width, or on a fast fling, it springs back and calls [onSplit]. A rightward
/// or mostly vertical drag is left to the scroll view.
class SwipeToSplit extends StatefulWidget {
  const SwipeToSplit({
    super.key,
    required this.child,
    required this.enabled,
    required this.onSplit,
  });

  final Widget child;
  final bool enabled;
  final VoidCallback onSplit;

  /// Share of the width that commits the swipe.
  static const double commitFraction = .3;

  /// A leftward fling faster than this commits at any distance (px/s).
  static const double flingVelocity = 700;

  @override
  State<SwipeToSplit> createState() => _SwipeToSplitState();
}

class _SwipeToSplitState extends State<SwipeToSplit>
    with SingleTickerProviderStateMixin {
  // Leftward travel in logical px, 0 at rest.
  late final AnimationController _travel;
  double _width = 0;

  @override
  void initState() {
    super.initState();
    _travel = AnimationController.unbounded(vsync: this);
  }

  @override
  void dispose() {
    _travel.dispose();
    super.dispose();
  }

  void _update(DragUpdateDetails d) {
    _travel
      ..stop()
      ..value = (_travel.value - d.delta.dx).clamp(0, _width);
  }

  void _end(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    final commit =
        _travel.value >= _width * SwipeToSplit.commitFraction ||
        v < -SwipeToSplit.flingVelocity;
    if (commit) {
      HapticFeedback.lightImpact();
      widget.onSplit();
    }
    _springBack(v);
  }

  void _springBack(double v) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _travel.value = 0;
      return;
    }
    _travel.animateWith(
      SpringSimulation(
        SpringDescription.withDampingRatio(mass: 1, stiffness: 400, ratio: 1),
        _travel.value,
        0,
        -v,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    return Semantics(
      explicitChildNodes: true,
      customSemanticsActions: {
        CustomSemanticsAction(label: l10n.swipeSplitLabel): widget.onSplit,
      },
      child: RawGestureDetector(
        behavior: HitTestBehavior.translucent,
        gestures: {
          _LeftSwipeRecognizer:
              GestureRecognizerFactoryWithHandlers<_LeftSwipeRecognizer>(
                _LeftSwipeRecognizer.new,
                (r) => r
                  ..onUpdate = _update
                  ..onEnd = _end
                  ..onCancel = () => _springBack(0),
              ),
        },
        child: LayoutBuilder(
          builder: (context, box) {
            _width = box.maxWidth;
            return ClipRect(
              child: AnimatedBuilder(
                animation: _travel,
                builder: (context, child) => Stack(
                  children: [
                    if (_travel.value > 0)
                      Positioned.fill(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: ExcludeSemantics(
                            child: Container(
                              width: _travel.value,
                              color: colors.accent,
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: Space.s24),
                              child: OverflowBox(
                                alignment: Alignment.centerRight,
                                minWidth: 0,
                                maxWidth: double.infinity,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.call_split_rounded,
                                      color: colors.onAccent,
                                    ),
                                    const SizedBox(width: Space.s8),
                                    Text(
                                      l10n.swipeSplitLabel,
                                      maxLines: 1,
                                      softWrap: false,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelLarge!
                                          .copyWith(color: colors.onAccent),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Transform.translate(
                      offset: Offset(-_travel.value, 0),
                      child: child,
                    ),
                  ],
                ),
                child: widget.child,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// A leftward horizontal drag that starts only after 18 px of travel with
/// |dx| above twice |dy|; anything else loses to the scroll view.
class _LeftSwipeRecognizer extends HorizontalDragGestureRecognizer {
  _LeftSwipeRecognizer() : super(debugOwner: null);

  Offset _moved = Offset.zero;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _moved = Offset.zero;
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) _moved += event.delta;
    super.handleEvent(event);
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) =>
      _moved.dx < 0 &&
      _moved.dx.abs() > kTouchSlop &&
      _moved.dx.abs() > 2 * _moved.dy.abs();
}
