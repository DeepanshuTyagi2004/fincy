import 'dart:ui';

import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_type.dart';
import '../app/theme/frame_tokens.dart';
import '../app/theme/lock_tokens.dart';
import '../app/theme/tokens.dart';
import '../l10n/gen/app_localizations.dart';
import 'control_tap.dart';
import 'fincy_button.dart';
import 'silk.dart';

/// A Premium feature teaser, the silk door: a card in the opposite colour to
/// the page with silk at its top, the [title], the [benefit] and an unlock
/// button. A [preview] of the real thing shows faint and blurred behind; it is
/// decoration and hidden from screen readers. [compare] is what Free and
/// Premium each show.
class LockedCard extends StatelessWidget {
  const LockedCard({
    super.key,
    required this.title,
    required this.benefit,
    required this.onUnlock,
    this.preview,
    this.compare,
  });

  final String title;
  final String benefit;
  final VoidCallback onUnlock;
  final Widget? preview;
  final (String free, String premium)? compare;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final preview = this.preview;
    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.card),
      child: ColoredBox(
        color: colors.ask,
        child: Silk(
          // The silk fades into the card, not into the page behind it.
          ground: colors.ask,
          child: Stack(
            children: [
              if (preview != null)
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: ExcludeFocus(
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: LockTokens.previewOpacity,
                          child: ImageFiltered(
                            imageFilter: ImageFilter.blur(
                              sigmaX: LockTokens.previewBlur,
                              sigmaY: LockTokens.previewBlur,
                            ),
                            child: Align(
                              alignment: Alignment.topCenter,
                              child: preview,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              OnAskCard(child: Builder(builder: _words)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _words(BuildContext context) {
    final colors = context.fincyColors;
    final l10n = AppLocalizations.of(context);
    final compare = this.compare;
    // Read as one phrase, set as one line.
    Widget shows(String label, String value) => Semantics(
      label: '$label $value',
      excludeSemantics: true,
      child: Wrap(
        spacing: Space.s4,
        children: [
          for (final part in [label, value])
            Text(part, style: FincyType.body.copyWith(color: colors.text)),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.all(Space.screen),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: Space.s48),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ExcludeSemantics(
              child: Icon(Icons.lock_outline_rounded, color: colors.text),
            ),
          ),
          const SizedBox(height: Space.s12),
          if (compare != null) ...[
            shows(l10n.premiumFreeShows, compare.$1),
            const SizedBox(height: Space.s8),
          ],
          Semantics(
            header: true,
            child: MediaQuery.withClampedTextScaling(
              // A long word at this size needs the whole of a narrow phone.
              maxScaleFactor:
                  MediaQuery.sizeOf(context).width < FrameTokens.narrow
                  ? 1
                  : FrameTokens.posterMaxScale,
              child: Text(
                title,
                style: FincyType.say48.copyWith(color: colors.text),
              ),
            ),
          ),
          const SizedBox(height: Space.s12),
          Text(benefit, style: FincyType.p.copyWith(color: colors.soft)),
          if (compare != null) ...[
            const SizedBox(height: Space.s12),
            shows(l10n.premiumPremiumShows, compare.$2),
          ],
          const SizedBox(height: Space.s24),
          FincyButton(label: l10n.lockedUnlock, onPressed: onUnlock),
        ],
      ),
    );
  }
}
