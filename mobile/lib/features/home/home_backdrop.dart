import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';

import '../../app/theme/tokens.dart';
import '../../widgets/fluted_hero.dart';

/// Full-bleed art behind the Home tab, drawn under the status bar through
/// `FincyScaffold.background`: the fluted hero sculpture, fading out below
/// the hero card.
class HomeBackdrop extends ConsumerWidget {
  const HomeBackdrop({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Align(
    alignment: Alignment.topCenter,
    child: SizedBox(
      height: Sizes.homeArtHeight,
      width: double.infinity,
      child: FlutedHero(
        animate: ref.watch(ambientMotionProvider),
        child: const SizedBox.shrink(),
      ),
    ),
  );
}
