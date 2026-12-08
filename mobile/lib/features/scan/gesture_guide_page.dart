import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/import_controller.dart' show platformProvider;
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_card.dart';
import '../profile/profile_frame.dart';

/// How to open the scanner with one press, for the phone in hand. Only the
/// phone itself knows its make, and no plugin here reads it, so an Android
/// phone sees every make's notes and the three ways that work on any
/// Android (widget, tile, app shortcut); an iPhone sees its own.
class GestureGuidePage extends ConsumerWidget {
  const GestureGuidePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final ios = ref.watch(platformProvider) == TargetPlatform.iOS;
    final sections = ios
        ? [(l10n.guideIphoneTitle, l10n.guideIphoneBody)]
        : [
            (l10n.guideSamsungTitle, l10n.guideSamsungBody),
            (l10n.guideNothingTitle, l10n.guideNothingBody),
            (l10n.guidePixelTitle, l10n.guidePixelBody),
            (l10n.guideWidgetTitle, l10n.guideWidgetBody),
            (l10n.guideTileTitle, l10n.guideTileBody),
            (l10n.guideShortcutTitle, l10n.guideShortcutBody),
          ];
    return ProfileFrame(
      title: l10n.guideTitle,
      children: [
        Text(
          l10n.guideIntro,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium!.copyWith(color: context.fincyColors.text2),
        ),
        for (final (title, body) in sections) ...[
          const SizedBox(height: Space.s16),
          _GuideCard(title: title, body: body),
        ],
      ],
    );
  }
}

class _GuideCard extends StatelessWidget {
  const _GuideCard({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return FincyCard(
      padding: FincyCard.inset,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, child: Text(title, style: text.titleMedium)),
          const SizedBox(height: Space.s8),
          Text(
            body,
            style: text.bodyMedium!.copyWith(color: context.fincyColors.text2),
          ),
        ],
      ),
    );
  }
}
