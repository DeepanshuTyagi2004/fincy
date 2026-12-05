import 'package:flutter/widgets.dart';

/// Full-bleed art behind the Home tab, drawn under the status bar through
/// `FincyScaffold.background` (the fluted hero). Empty until the Home screen
/// supplies it.
class HomeBackdrop extends StatelessWidget {
  const HomeBackdrop({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
