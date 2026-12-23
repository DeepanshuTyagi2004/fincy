import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_motion.dart';
import '../app/theme/fincy_type.dart';
import '../app/theme/frame_tokens.dart';
import '../app/theme/pigments.dart';
import '../app/theme/tokens.dart';
import 'control_tap.dart';
import 'fincy_button.dart';
import 'poster_text.dart';
import 'silk.dart';
import 'states.dart';

/// Opens a [SilkDialog] at the foot of the screen: it rises into place (at once
/// under reduced motion) and a tap outside closes it with null.
Future<T?> showFincyDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  final reduced = MediaQuery.disableAnimationsOf(context);
  final colors = context.fincyColors;
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: colors.ink.withValues(alpha: Opacities.scrim),
    transitionDuration: reduced ? Duration.zero : FincyDurations.sheetClose,
    pageBuilder: (context, _, _) => SafeArea(child: builder(context)),
    transitionBuilder: (context, animation, _, child) => FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: animation
            .drive(CurveTween(curve: FincyCurves.standard))
            .drive(
              Tween(begin: const Offset(0, 1) / Space.s8, end: Offset.zero),
            ),
        child: child,
      ),
    ),
  );
}

/// The dialog on a silk foot: a card in the opposite colour to the page, quiet
/// silk at its top, a large question, what happens next and two buttons (the
/// confirming one first). [destructive] turns the silk and the confirm label to
/// the danger colour. Without [secondaryLabel] there is one button. [child]
/// (a field, a list) goes between the message and the buttons.
class SilkDialog extends StatelessWidget {
  const SilkDialog({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.onConfirm,
    this.secondaryLabel,
    this.onSecondary,
    this.destructive = false,
    this.child,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final VoidCallback? onConfirm;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final bool destructive;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Dialog(
      alignment: Alignment.bottomCenter,
      insetPadding: const EdgeInsets.all(FrameTokens.dialogMargin),
      backgroundColor: colors.ask,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FrameTokens.dialogRadius),
      ),
      child: SizedBox(
        width: Sizes.maxContentWidth,
        child: SingleChildScrollView(
          child: Silk(
            pigment: Pigments.of(destructive ? 'rent' : 'personal_transfer'),
            flow: SilkFlow.ribbon,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.screen,
                FrameTokens.dialogSilk,
                Space.screen,
                Space.screen,
              ),
              child: OnAskCard(
                // Danger must read on the inverted card: it takes the other
                // theme's red.
                child: Builder(
                  builder: (context) {
                    final theme = Theme.of(context);
                    final turned = context.fincyColors.copyWith(
                      error:
                          (dark ? FincyColors.light : FincyColors.dark).error,
                    );
                    return Theme(
                      data: theme.copyWith(extensions: [turned]),
                      child: _content(turned),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(FincyColors turned) {
    final confirm = FincyButton(
      label: confirmLabel,
      kind: destructive ? FincyButtonKind.destructive : FincyButtonKind.primary,
      onPressed: onConfirm,
    );
    final second = secondaryLabel;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: PosterText(
            title,
            style: FincyType.say34.copyWith(color: turned.text),
          ),
        ),
        const SizedBox(height: Space.s12),
        Text(message, style: FincyType.p.copyWith(color: turned.soft)),
        if (child != null) ...[const SizedBox(height: Space.s16), child!],
        const SizedBox(height: Space.s24),
        if (second == null)
          confirm
        else
          ButtonPair(
            secondary: confirm,
            primary: FincyButton(
              label: second,
              kind: FincyButtonKind.secondary,
              onPressed: onSecondary,
            ),
          ),
      ],
    );
  }
}

/// Asks before something that cannot be undone. True only when the user
/// confirms; cancel, or a tap outside, is false. The confirm button is styled
/// as destructive, and the two buttons stack at large text sizes.
Future<bool> confirmDestructive(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required String cancelLabel,
}) async {
  final confirmed = await showFincyDialog<bool>(
    context,
    builder: (context) => SilkDialog(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      destructive: true,
      onConfirm: () => Navigator.pop(context, true),
      secondaryLabel: cancelLabel,
      onSecondary: () => Navigator.pop(context, false),
    ),
  );
  return confirmed ?? false;
}
