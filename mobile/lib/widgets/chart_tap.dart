import 'package:flutter/material.dart';

/// Makes a dot chart a button (#106): a tap opens the chart's most specific
/// view. The tap is resolved from where it landed, so a small bar or cell is
/// reached through the whole chart and never needs a 48 dp target of its own.
///
/// [onTap] gets the tap position and the chart's size; [slotOf] turns that
/// into a column or row. A screen reader has no position, so it gets
/// [semanticAt], by default the right edge (the newest bar).
class ChartTap extends StatelessWidget {
  const ChartTap({
    super.key,
    required this.label,
    required this.hint,
    required this.onTap,
    required this.child,
    this.semanticAt = _rightEdge,
  });

  final String label;

  /// What opens, e.g. "Opens the calendar".
  final String hint;
  final void Function(Offset position, Size size) onTap;
  final Offset Function(Size size) semanticAt;
  final Widget child;

  static Offset _rightEdge(Size size) => Offset(size.width, size.height / 2);

  @override
  Widget build(BuildContext context) {
    void open(Offset position) =>
        onTap(position, (context.findRenderObject()! as RenderBox).size);
    return Semantics(
      button: true,
      label: label,
      hint: hint,
      onTap: () =>
          open(semanticAt((context.findRenderObject()! as RenderBox).size)),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) => open(d.localPosition),
        child: ExcludeSemantics(child: child),
      ),
    );
  }
}

/// The slot, 0 to [count] - 1, that [position] falls in along [extent] split
/// into [count] equal slots. A position outside the chart snaps to its edge.
int slotOf(double position, double extent, int count) =>
    (position / extent * count).floor().clamp(0, count - 1);
