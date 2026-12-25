import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/tokens.dart';

/// How far the bottom of the screen is covered, for scrolling bodies to pad
/// their end with: the floating nav bar's height plus the home indicator (or
/// just the home indicator when there is no nav). Lists end above the nav but
/// scroll under it.
class FincyContentInset extends InheritedWidget {
  const FincyContentInset({
    super.key,
    required this.bottom,
    this.top = 0,
    required super.child,
  });

  final double bottom;

  /// The status bar height the body is padded by.
  final double top;

  /// The status bar height above a body, for art that runs under it; 0
  /// outside a [FincyScaffold].
  static double topOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FincyContentInset>()?.top ?? 0;

  /// The bottom padding a scrolling body should add; 0 outside a
  /// [FincyScaffold].
  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FincyContentInset>()?.bottom ??
      0;

  @override
  bool updateShouldNotify(FincyContentInset old) =>
      bottom != old.bottom || top != old.top;
}

/// Mounted scaffolds that have a floating nav bar, for [fincySnackNavLift].
final _navScaffolds = <_FincyScaffoldState>{};

/// How far a snackbar lifts to clear the floating nav bar: the nav's height
/// when a page with one is the page on top, else 0 (the Scaffold adds the home
/// indicator itself). Read when the snack is shown, as its margin: lifting it
/// with padding inside the snack would leave its invisible part over the nav,
/// swallowing taps.
double fincySnackNavLift() {
  for (final s in _navScaffolds) {
    if (s._route?.isCurrent ?? true) return s._navHeight;
  }
  return 0;
}

/// The screen frame: edge-to-edge background, system bar icons that follow the
/// theme, content centred up to 600 dp, and the notch and home indicator
/// insets. It is the only place that reads `MediaQuery.padding`; screens do
/// not add `SafeArea` themselves.
///
/// [bottomNav] floats over the content like the prototype's glass nav; read
/// [FincyContentInset] to pad the end of a scrolling [body]. [body] should
/// scroll when it can outgrow the screen; the frame shrinks it above the
/// keyboard. Tapping outside a text field dismisses the keyboard.
///
/// A snackbar lifts above [bottomNav] through [fincySnackNavLift]; the body's
/// `MediaQuery.padding` is untouched by it.
class FincyScaffold extends StatefulWidget {
  const FincyScaffold({
    super.key,
    required this.body,
    this.bottomNav,
    this.floating,
    this.background,
    this.bleed = false,
  });

  final Widget body;

  /// Floats over the bottom of the body, above the home indicator.
  final Widget? bottomNav;

  /// A floating action, kept above [bottomNav] and the home indicator.
  final Widget? floating;

  /// Drawn full-bleed behind everything, under the status bar too (the Home
  /// hero art).
  final Widget? background;

  /// The body runs under the status bar and pads itself
  /// ([FincyContentInset.topOf]).
  final bool bleed;

  /// The system bars over a [dark] or a light page.
  static SystemUiOverlayStyle barsOver(Color bg, {required bool dark}) =>
      SystemUiOverlayStyle(
        statusBarColor: bg.withValues(alpha: 0),
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: bg.withValues(alpha: 0),
        systemNavigationBarIconBrightness: dark
            ? Brightness.light
            : Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      );

  @override
  State<FincyScaffold> createState() => _FincyScaffoldState();
}

class _FincyScaffoldState extends State<FincyScaffold> {
  double _navHeight = 0;
  ModalRoute<Object?>? _route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  @override
  void dispose() {
    _navScaffolds.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final media = MediaQuery.of(context);
    // The keyboard covers the home indicator, so its inset is no longer needed.
    final bottomInset = math.max(
      0.0,
      media.padding.bottom - media.viewInsets.bottom,
    );
    final nav = widget.bottomNav;
    if (nav == null) {
      _navScaffolds.remove(this);
    } else {
      _navScaffolds.add(this);
    }
    final covered = bottomInset + (nav == null ? 0.0 : _navHeight);

    Widget centred(Widget child) => Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Sizes.maxContentWidth),
        child: SizedBox.expand(child: child),
      ),
    );

    final overlay = Stack(
      fit: StackFit.expand,
      children: [
        ?widget.background,
        centred(
          Padding(
            padding: widget.bleed
                ? EdgeInsets.zero
                : EdgeInsets.only(top: media.padding.top),
            child: FincyContentInset(
              bottom: covered,
              top: media.padding.top,
              child: widget.body,
            ),
          ),
        ),
        // Under the home indicator the nav's fade ends on the page colour.
        if (nav != null && bottomInset > 0)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: bottomInset,
            child: ColoredBox(color: colors.bg),
          ),
        if (nav != null)
          Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: Sizes.maxContentWidth,
              ),
              child: Padding(
                padding: EdgeInsets.only(bottom: bottomInset),
                child: _MeasureHeight(
                  onChange: (h) {
                    if (mounted) setState(() => _navHeight = h);
                  },
                  child: nav,
                ),
              ),
            ),
          ),
        if (widget.floating != null)
          Align(
            alignment: AlignmentDirectional.bottomEnd,
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                end: Space.s16,
                bottom: covered + Space.s16,
              ),
              child: widget.floating,
            ),
          ),
      ],
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: FincyScaffold.barsOver(colors.bg, dark: dark),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        // Else a screen reader finds the whole page as one button.
        excludeFromSemantics: true,
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: Scaffold(
          backgroundColor: colors.bg,
          resizeToAvoidBottomInset: true,
          body: overlay,
        ),
      ),
    );
  }
}

/// Reports its child's height after layout (once per change).
class _MeasureHeight extends SingleChildRenderObjectWidget {
  const _MeasureHeight({required this.onChange, required super.child});

  final ValueChanged<double> onChange;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasureHeight(onChange);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderMeasureHeight renderObject,
  ) => renderObject.onChange = onChange;
}

class _RenderMeasureHeight extends RenderProxyBox {
  _RenderMeasureHeight(this.onChange);

  ValueChanged<double> onChange;
  double? _last;

  @override
  void performLayout() {
    super.performLayout();
    final height = size.height;
    if (height == _last) return;
    _last = height;
    SchedulerBinding.instance.addPostFrameCallback((_) => onChange(height));
  }
}
