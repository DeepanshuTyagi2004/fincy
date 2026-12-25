import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'reveal.dart';

/// One choice of a [DrawerWrap] and, while it is open, what opens under it.
typedef DrawerItem = ({Widget item, Widget? drawer});

/// A `Wrap` whose items can open like a dropdown: a [DrawerItem.drawer] takes
/// the full width right under the line its item is on, and the lines below
/// glide down. The items on that line stay where they are.
class DrawerWrap extends StatelessWidget {
  const DrawerWrap({
    super.key,
    required this.items,
    this.spacing = 0,
    this.runSpacing = 0,
  });

  final List<DrawerItem> items;
  final double spacing;
  final double runSpacing;

  @override
  Widget build(BuildContext context) => _DrawerWrap(
    spacing: spacing,
    runSpacing: runSpacing,
    children: [
      for (final (:item, :drawer) in items) ...[
        KeyedSubtree(
          key: item.key == null ? null : ValueKey(('item', item.key)),
          child: item,
        ),
        Reveal(
          key: item.key == null ? null : ValueKey(('drawer', item.key)),
          child: drawer,
        ),
      ],
    ],
  );
}

class _DrawerWrap extends MultiChildRenderObjectWidget {
  const _DrawerWrap({
    required this.spacing,
    required this.runSpacing,
    required super.children,
  });

  final double spacing;
  final double runSpacing;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderDrawerWrap(spacing, runSpacing);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderDrawerWrap renderObject,
  ) => renderObject
    ..spacing = spacing
    ..runSpacing = runSpacing;
}

class _ParentData extends ContainerBoxParentData<RenderBox> {}

/// The children come in pairs: an item, then its drawer.
class _RenderDrawerWrap extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ParentData> {
  _RenderDrawerWrap(this._spacing, this._runSpacing);

  double _spacing;
  set spacing(double value) {
    if (value == _spacing) return;
    _spacing = value;
    markNeedsLayout();
  }

  double _runSpacing;
  set runSpacing(double value) {
    if (value == _runSpacing) return;
    _runSpacing = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ParentData) child.parentData = _ParentData();
  }

  /// Lays the pairs out with [layout] and reports each child's place.
  Size _arrange(
    BoxConstraints constraints,
    ChildLayouter layout, [
    void Function(RenderBox child, Offset at)? place,
  ]) {
    final width = constraints.maxWidth;
    final loose = BoxConstraints(maxWidth: width);
    final full = BoxConstraints.tightFor(width: width);
    var x = 0.0;
    var top = 0.0;
    var lineHeight = 0.0;
    var line = <RenderBox>[];

    void endLine() {
      top += lineHeight;
      for (final drawer in line) {
        final height = layout(drawer, full).height;
        place?.call(drawer, Offset(0, top));
        top += height;
      }
      x = 0;
      lineHeight = 0;
      line = [];
    }

    for (var item = firstChild; item != null;) {
      final drawer = childAfter(item)!;
      final size = layout(item, loose);
      if (line.isNotEmpty && x + size.width > width + precisionErrorTolerance) {
        endLine();
        top += _runSpacing;
      }
      place?.call(item, Offset(x, top));
      x += size.width + _spacing;
      lineHeight = math.max(lineHeight, size.height);
      line.add(drawer);
      item = childAfter(drawer);
    }
    endLine();
    return constraints.constrain(Size(width, top));
  }

  @override
  void performLayout() {
    assert(constraints.hasBoundedWidth, 'A DrawerWrap needs a bounded width');
    size = _arrange(
      constraints,
      ChildLayoutHelper.layoutChild,
      (child, at) => (child.parentData! as _ParentData).offset = at,
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _arrange(constraints, ChildLayoutHelper.dryLayoutChild);

  @override
  double computeMinIntrinsicHeight(double width) =>
      getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
