import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';
import '../../widgets/fincy_scaffold.dart';

/// Stands in for a screen that a later task builds, so every route resolves.
/// Shows the route path; replaced screen by screen.
class PlaceholderPage extends StatelessWidget {
  const PlaceholderPage({super.key, required this.path});

  final String path;

  @override
  Widget build(BuildContext context) => FincyScaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(Space.screen),
        child: Text(path, style: Theme.of(context).textTheme.headlineMedium),
      ),
    ),
  );
}
