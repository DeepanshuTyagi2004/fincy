import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme/tokens.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fluted_hero.dart';

/// The fluted hero sculpture at the top of the Home page, fading out below
/// the hero card. At rest it runs under the status bar; it moves with
/// [scroll] like the rest of the page top.
class HomeBackdrop extends ConsumerWidget {
  const HomeBackdrop({super.key, required this.scroll});

  /// The controller of the Home scroll view; without a position the art stays
  /// at rest.
  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Positioned(
    top: -FincyContentInset.topOf(context),
    left: 0,
    right: 0,
    height: Sizes.homeArtHeight,
    child: IgnorePointer(
      child: AnimatedBuilder(
        animation: scroll,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, scroll.hasClients ? -scroll.offset : 0),
          child: child,
        ),
        child: FlutedHero(
          animate: ref.watch(ambientMotionProvider),
          child: const SizedBox.shrink(),
        ),
      ),
    ),
  );
}
