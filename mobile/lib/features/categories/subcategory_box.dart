import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../app/theme/control_tokens.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';

/// The box that opens under a chosen category and holds its subcategories: a
/// faint wash of the [category]'s colour with a thin line of it around.
///
/// One that opens on a tap below the fold is scrolled into view as it grows;
/// one that is open when its page first shows leaves the page where it is.
class SubcategoryBox extends StatefulWidget {
  SubcategoryBox({required this.category, required this.child})
    : super(key: ValueKey('sub-box-$category'));

  final String category;
  final Widget child;

  @override
  State<SubcategoryBox> createState() => _SubcategoryBoxState();
}

class _SubcategoryBoxState extends State<SubcategoryBox> {
  bool _placed = false;

  /// Where the page and the box stood on the last frame, and for how many
  /// frames nothing has moved: a box above may still be closing.
  (double, double)? _at;
  int _still = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_placed) return;
    _placed = true;
    final position = Scrollable.maybeOf(context)?.position;
    if (position == null || !position.hasContentDimensions) return;
    WidgetsBinding.instance.addPostFrameCallback(_follow);
  }

  /// Keeps the box, and the line of its category above it, in view.
  void _follow(Duration _) {
    if (!mounted) return;
    final position = Scrollable.maybeOf(context)?.position;
    final box = context.findRenderObject();
    if (position == null || box is! RenderBox || !box.attached) return;
    final viewport = RenderAbstractViewport.maybeOf(box);
    if (viewport == null) return;
    final rect = Rect.fromLTRB(
      0,
      -ControlTokens.boxLead,
      box.size.width,
      box.size.height,
    );
    final top = viewport.getOffsetToReveal(box, 0, rect: rect).offset;
    final bottom = viewport.getOffsetToReveal(box, 1, rect: rect).offset;
    final at = (position.maxScrollExtent, top);
    if (at == _at) {
      // Never scrolls while nothing moves: the user may be scrolling.
      if (++_still < _restFrames) {
        WidgetsBinding.instance.addPostFrameCallback(_follow);
      }
      return;
    }
    _still = 0;
    _at = at;
    // Up to the top edge last, so one taller than the page shows its start.
    final to = math
        .min(math.max(position.pixels, bottom), top)
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    if (to != position.pixels) position.jumpTo(to);
    WidgetsBinding.instance.addPostFrameCallback(_follow);
  }

  /// An animation's first tick is at time zero, so one still frame is not rest.
  static const _restFrames = 3;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final dye = colors.category(widget.category).dye;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: Space.s8, bottom: Space.s4),
      padding: const EdgeInsets.symmetric(
        horizontal: Space.s12,
        vertical: Space.s4,
      ),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        // Mixed like a chip's own fill, so the chips stand out on it.
        color: Color.lerp(colors.page, dye, ControlTokens.boxTint),
        borderRadius: BorderRadius.circular(Radii.tile),
        border: Border.all(color: dye.withValues(alpha: ControlTokens.boxLine)),
      ),
      child: widget.child,
    );
  }
}
