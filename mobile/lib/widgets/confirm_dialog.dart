import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/tokens.dart';
import 'fincy_button.dart';
import 'states.dart';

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
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) {
      final text = Theme.of(context).textTheme;
      return Dialog(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Space.s24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: text.titleLarge),
              const SizedBox(height: Space.s8),
              Text(
                message,
                style: text.bodyMedium!.copyWith(
                  color: context.fincyColors.text2,
                ),
              ),
              const SizedBox(height: Space.s24),
              ButtonPair(
                secondary: FincyButton(
                  label: cancelLabel,
                  kind: FincyButtonKind.secondary,
                  onPressed: () => Navigator.pop(context, false),
                ),
                primary: FincyButton(
                  label: confirmLabel,
                  kind: FincyButtonKind.destructive,
                  onPressed: () => Navigator.pop(context, true),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
  return confirmed ?? false;
}
