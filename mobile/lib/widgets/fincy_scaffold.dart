import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/theme/fincy_colors.dart';

/// Widest the content gets on tablets and unfolded foldables (UI_RULES.md §5).
const double _maxContentWidth = 600;

/// The screen frame: edge-to-edge background, system bar icons that follow the
/// theme, content centred up to 600 dp, and the notch and home indicator
/// insets. It is the only place that reads `MediaQuery.padding`; screens do
/// not add `SafeArea` themselves.
///
/// [body] should scroll when it can outgrow the screen; the frame shrinks it
/// above the keyboard. Tapping outside a text field dismisses the keyboard.
class FincyScaffold extends StatelessWidget {
  const FincyScaffold({
    super.key,
    required this.body,
    this.bottomNav,
    this.floating,
    this.background,
  });

  final Widget body;

  /// Pinned under the body, above the home indicator.
  final Widget? bottomNav;

  /// A floating action, kept above [bottomNav] and the home indicator.
  final Widget? floating;

  /// Drawn full-bleed behind everything, under the status bar too (the Home
  /// hero art).
  final Widget? background;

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

    // Only the last widget in the column sits on the home indicator.
    final belowBody = bottomNav == null ? bottomInset : 0.0;

    Widget centred(Widget child) => Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxContentWidth),
        child: SizedBox.expand(child: child),
      ),
    );

    final content = centred(
      Padding(
        padding: EdgeInsets.only(top: media.padding.top, bottom: belowBody),
        child: body,
      ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: colors.bg.withValues(alpha: 0),
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: colors.bg.withValues(alpha: 0),
        systemNavigationBarIconBrightness: dark
            ? Brightness.light
            : Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: Scaffold(
          backgroundColor: colors.bg,
          resizeToAvoidBottomInset: true,
          floatingActionButton: floating == null
              ? null
              : Padding(
                  padding: EdgeInsets.only(bottom: belowBody),
                  child: floating,
                ),
          bottomNavigationBar: bottomNav == null
              ? null
              : Align(
                  alignment: Alignment.bottomCenter,
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: _maxContentWidth,
                    ),
                    child: Padding(
                      padding: EdgeInsets.only(bottom: bottomInset),
                      child: bottomNav,
                    ),
                  ),
                ),
          body: background == null
              ? content
              : Stack(fit: StackFit.expand, children: [background!, content]),
        ),
      ),
    );
  }
}
