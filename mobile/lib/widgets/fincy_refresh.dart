import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';

/// Pull to refresh (#115): Flutter's [RefreshIndicator] in the accent colour
/// on a raised surface. [child] must scroll even when its content is short
/// (`AlwaysScrollableScrollPhysics`), or nothing can be pulled.
class FincyRefresh extends StatelessWidget {
  const FincyRefresh({super.key, required this.onRefresh, required this.child});

  final RefreshCallback onRefresh;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return RefreshIndicator(
      onRefresh: onRefresh,
      color: colors.accent,
      backgroundColor: colors.surface2,
      child: child,
    );
  }
}
