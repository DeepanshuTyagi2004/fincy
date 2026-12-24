import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_motion.dart';
import '../app/theme/fincy_type.dart';
import '../app/theme/frame_tokens.dart';
import '../app/theme/pigments.dart';
import '../app/theme/tokens.dart';
import '../l10n/gen/app_localizations.dart';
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

/// The dialog on a silk foot: a brass card, quiet silk at its
/// top, the question, what goes and what stays, and two buttons (the
/// confirming one first). [destructive], for what cannot be taken back, fills
/// the confirming button red. [message] says what the two lines cannot, and
/// [child] (a field, a list) goes between it and the buttons.
class SilkDialog extends StatelessWidget {
  const SilkDialog({
    super.key,
    required this.title,
    this.goes,
    this.stays,
    this.message,
    required this.confirmLabel,
    required this.onConfirm,
    required this.secondaryLabel,
    this.onSecondary,
    this.destructive = false,
    this.child,
  });

  final String title;
  final String? goes;
  final String? stays;
  final String? message;
  final String confirmLabel;
  final VoidCallback? onConfirm;
  final String secondaryLabel;
  final VoidCallback? onSecondary;
  final bool destructive;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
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
            pigment: Pigments.plain,
            flow: SilkFlow.ribbon,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.screen,
                FrameTokens.dialogSilk,
                Space.screen,
                Space.screen,
              ),
              child: OnAskCard(
                // The card is dark in both themes, so danger takes the red of
                // the ink theme.
                child: Builder(
                  builder: (context) {
                    final theme = Theme.of(context);
                    final turned = context.fincyColors.copyWith(
                      error: FincyColors.dark.error,
                    );
                    return Theme(
                      data: theme.copyWith(extensions: [turned]),
                      child: _content(context, turned),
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

  Widget _content(BuildContext context, FincyColors turned) {
    final l10n = AppLocalizations.of(context);
    final confirm = FincyButton(
      label: confirmLabel,
      kind: destructive ? FincyButtonKind.danger : FincyButtonKind.primary,
      onPressed: onConfirm,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: PosterText(
            title,
            style: FincyType.askTitle.copyWith(color: turned.text),
          ),
        ),
        if (goes case final goes?) _Fact(l10n.confirmGoes, goes),
        if (stays case final stays?) _Fact(l10n.confirmStays, stays),
        if (message case final message?) ...[
          const SizedBox(height: Space.s12),
          Text(message, style: FincyType.p.copyWith(color: turned.soft)),
        ],
        if (child != null) ...[const SizedBox(height: Space.s16), child!],
        const SizedBox(height: Space.s24),
        ButtonPair(
          secondary: confirm,
          primary: FincyButton(
            label: secondaryLabel,
            kind: FincyButtonKind.secondary,
            onPressed: onSecondary,
          ),
        ),
      ],
    );
  }
}

/// "Goes" or "Stays", then what does.
class _Fact extends StatelessWidget {
  const _Fact(this.label, this.what);

  final String label;
  final String what;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final name = Text(label, style: FincyType.p.copyWith(color: colors.soft));
    final words = Text(what, style: FincyType.p.copyWith(color: colors.text));
    return Padding(
      padding: const EdgeInsets.only(top: Space.s12),
      child: MergeSemantics(
        // Large text: the words take the whole width under their label.
        child: stackButtons(context)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [name, words],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: FrameTokens.dialogLabel,
                    ),
                    child: name,
                  ),
                  Expanded(child: words),
                ],
              ),
      ),
    );
  }
}

/// Asks before something is removed: what [goes] and what [stays]. True only
/// when the user confirms; cancel, or a tap outside, is false. The confirm
/// button is red unless the loss is not [permanent]; the two buttons stack at
/// large text sizes.
Future<bool> confirmDestructive(
  BuildContext context, {
  required String title,
  required String goes,
  String? stays,
  String? note,
  required String confirmLabel,
  required String cancelLabel,
  bool permanent = true,
}) async {
  final confirmed = await showFincyDialog<bool>(
    context,
    builder: (context) => SilkDialog(
      title: title,
      goes: goes,
      stays: stays,
      message: note,
      confirmLabel: confirmLabel,
      destructive: permanent,
      onConfirm: () => Navigator.pop(context, true),
      secondaryLabel: cancelLabel,
      onSecondary: () => Navigator.pop(context, false),
    ),
  );
  return confirmed ?? false;
}
