import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_type.dart';
import '../app/theme/tokens.dart';
import 'fincy_button.dart';
import 'silk_panel.dart';

/// A notice on a page, on black and brass: what is wrong or waiting ([title],
/// [detail]), one thing to do about it and a way to put it away. With one
/// button it is a single row, unless text is large.
class FincyBanner extends StatelessWidget {
  const FincyBanner({
    super.key,
    required this.title,
    this.detail,
    required this.actionLabel,
    required this.onAction,
    this.dismissLabel,
    this.onDismiss,
    this.actionKey,
    this.dismissKey,
  }) : assert((dismissLabel == null) == (onDismiss == null));

  final String title;
  final String? detail;
  final String actionLabel;
  final VoidCallback onAction;
  final String? dismissLabel;
  final VoidCallback? onDismiss;

  /// Keys for the two controls, for tests and focus.
  final Key? actionKey;
  final Key? dismissKey;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    child: SilkPanel(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.screen,
        vertical: Space.s12,
      ),
      child: Builder(builder: _content),
    ),
  );

  Widget _content(BuildContext context) {
    final colors = context.fincyColors;
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: FincyType.body.copyWith(
            fontWeight: FontWeight.w500,
            color: colors.text,
          ),
        ),
        if (detail != null)
          Padding(
            padding: const EdgeInsets.only(top: Space.s4),
            child: Text(
              detail!,
              style: FincyType.p.copyWith(color: colors.soft),
            ),
          ),
      ],
    );
    final action = FincyButton(
      key: actionKey,
      label: actionLabel,
      onPressed: onAction,
      expand: false,
    );
    if (dismissLabel == null && !stackButtons(context)) {
      return Row(
        spacing: Space.s12,
        children: [
          Expanded(child: words),
          action,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Space.s12,
      children: [
        words,
        Wrap(
          spacing: Space.s8,
          runSpacing: Space.s8,
          children: [
            action,
            if (dismissLabel != null)
              FincyButton(
                key: dismissKey,
                label: dismissLabel!,
                onPressed: onDismiss,
                kind: FincyButtonKind.secondary,
                expand: false,
              ),
          ],
        ),
      ],
    );
  }
}
