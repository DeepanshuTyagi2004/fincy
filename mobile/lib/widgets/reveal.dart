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
/// content (taking no touches or focus and hidden from screen readers) until
/// it has closed. Under reduced motion it shows and goes at once.
///
/// [loading]: the data is not known yet (a provider loading with no value).
/// Nothing changes meanwhile: what shows stays, what is hidden stays hidden,
/// so a reload never closes and reopens a section. A section there when this
/// first builds, or there with the first data after a first load, shows at
/// once (it does not grow in on top of the screen's entrance).
///
/// The content is laid out once at its own size; per frame only the share
/// of it that shows, the clip and the fade change. At rest nothing is
/// clipped, so a card flying off a deck inside can paint past the edges.
class Reveal extends StatefulWidget {
  const Reveal({super.key, this.child, this.loading = false});

  final Widget? child;
  final bool loading;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _share;
  late final Animation<double> _fade;

  /// Whether it is open or opening (else closed or closing).
  late bool _open;

  /// Some data was known since it was built.
  late bool _loaded;

  /// What shows: the child, or the last one while it closes or loads.
  Widget? _shown;

  @override
  void initState() {
    super.initState();
    // All from the first widget, here: a lazy field would read a later one.
    _loaded = !widget.loading;
    _open = _loaded && widget.child != null;
    _shown = _open ? widget.child : null;
    _share = AnimationController.unbounded(vsync: this, value: _open ? 1 : 0);
    _fade = _share.drive(_Unit());
  }

  @override
  void didUpdateWidget(Reveal old) {
    super.didUpdateWidget(old);
    if (widget.loading) return;
    final child = widget.child;
    final open = child != null;
    if (open) _shown = child;
    if (!_loaded) {
      // The first data: it was never shown, so no motion.
      _loaded = true;
      _open = open;
      _share.value = open ? 1 : 0;
      return;
    }
    if (open == _open) return;
    _open = open;
    if (open) {
      springTo(context, _share, 1, FincySprings.shareSettle);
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
          if (mounted && !_open) setState(() => _shown = null);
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
    final leaving = !_open;
    return AnimatedBuilder(
      animation: _share,
      child: IgnorePointer(
        ignoring: leaving,
        child: ExcludeSemantics(
          excluding: leaving,
          // Closing content drops focus (and the keyboard) at once.
          child: ExcludeFocus(excluding: leaving, child: shown),
        ),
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

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final full = child!.getDryLayout(constraints);
    return constraints.constrain(Size(full.width, full.height * _share));
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      child!.getMinIntrinsicHeight(width) * _share;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      child!.getMaxIntrinsicHeight(width) * _share;
}
