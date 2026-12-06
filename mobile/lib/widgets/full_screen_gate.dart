import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/rings_tokens.dart';
import '../app/theme/tokens.dart';

/// An edge-to-edge opaque surface for one-purpose gates (countdown, block,
/// lock): background with a soft accent glow, content kept clear of the status
/// bar, notch and home indicator (prototype `.gate`).
class FullScreenGate extends StatelessWidget {
  const FullScreenGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return SizedBox.expand(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.bg,
          gradient: RadialGradient(
            center: const Alignment(0, GateTokens.glowY),
            radius: GateTokens.glowRadius,
            colors: [
              colors.accent.withValues(alpha: GateTokens.glowAlpha),
              colors.accent.withValues(alpha: 0),
            ],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.s24,
              vertical: Space.s16,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
