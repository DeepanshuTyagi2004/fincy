import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../app/theme/fincy_motion.dart';
import 'size_spring.dart';

/// A section that appears and goes with its data (Home's decks, the linked
/// row, a notice, the month warning line): give [child] while it shows and
/// null while it does not.
///
/// Its height grows from 0 or shrinks to 0 on the size spring
/// ([FincySprings], `springTo`) while its content fades, so what is below
/// glides instead of jumping in one frame. A section that goes keeps its last
/// content (taking no touches and hidden from screen readers) until it has
/// closed. Under reduced motion it shows and goes at once. A section there
/// when this first builds shows at once.
///
/// The content is laid out once at its own size; per frame only the share
/// of it that shows, the clip and the fade change. At rest nothing is
/// clipped, so a card flying off a deck inside can paint past the edges.
class Reveal extends StatefulWidget {
  const Reveal({super.key, this.child});

  final Widget? child;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _share;
  late final Animation<double> _fade;

  /// What shows: the child, or the last one while it closes.
  late Widget? _shown = widget.child;

  @override
  void initState() {
    super.initState();
    // Not lazy: the value depends on the first widget's child.
    _share = AnimationController.unbounded(
      vsync: this,
      value: widget.child == null ? 0 : 1,
    );
    _fade = _share.drive(_Unit());
  }

  @override
  void didUpdateWidget(Reveal old) {
    super.didUpdateWidget(old);
    final child = widget.child;
    if (child != null) {
      _shown = child;
      if (old.child == null) {
        springTo(context, _share, 1, FincySprings.shareSettle);
      }
    } else if (old.child == null) {
      return;
    } else if (MediaQuery.disableAnimationsOf(context)) {
      _share.value = 0;
      _shown = null;
    } else {
      springTo(
        context,
        _share,
        0,
        FincySprings.shareSettle,
        onDone: () {
          // Gone for good unless it came back meanwhile.
          if (mounted && widget.child == null) setState(() => _shown = null);
        },
      );
    }
  }

  @override
  void dispose() {
    _share.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    if (shown == null) return const SizedBox.shrink();
    final leaving = widget.child == null;
    return AnimatedBuilder(
      animation: _share,
      child: IgnorePointer(
        ignoring: leaving,
        child: ExcludeSemantics(excluding: leaving, child: shown),
      ),
      builder: (context, child) {
        final share = _share.value;
        final settled = share == 1 && !_share.isAnimating;
        return FadeTransition(
          opacity: _fade,
          child: ClipRect(
            clipBehavior: settled ? Clip.none : Clip.hardEdge,
            child: _Share(share: share < 0 ? 0 : share, child: child),
          ),
        );
      },
    );
  }
}

/// The spring's value kept within 0 to 1, for the fade.
class _Unit extends Animatable<double> {
  @override
  double transform(double t) => t.clamp(0.0, 1.0);
}

/// As tall as [share] of its child, which is laid out at its own size with
/// the constraints given (so a new share never lays the child out again).
class _Share extends SingleChildRenderObjectWidget {
  const _Share({required this.share, super.child});

  final double share;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderShare(share);

  @override
  void updateRenderObject(BuildContext context, _RenderShare renderObject) =>
      renderObject.share = share;
}

class _RenderShare extends RenderProxyBox {
  _RenderShare(this._share);

  double _share;

  set share(double value) {
    if (value == _share) return;
    _share = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final child = this.child!;
    child.layout(constraints, parentUsesSize: true);
    size = constraints.constrain(
      Size(child.size.width, child.size.height * _share),
    );
  }
}
