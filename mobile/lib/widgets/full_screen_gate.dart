import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/tokens.dart';

/// An edge-to-edge opaque surface for one-purpose gates (countdown, block,
/// lock): the flat page, content kept clear of the status bar, notch and home
/// indicator.
class FullScreenGate extends StatelessWidget {
  const FullScreenGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return SizedBox.expand(
      child: ColoredBox(
        color: colors.bg,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.screen,
              vertical: Space.s16,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
