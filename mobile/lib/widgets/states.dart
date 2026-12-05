import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/tokens.dart';
import 'fincy_button.dart';

/// Shows the wait. Under reduced motion the spinner gives way to the message
/// alone, so nothing animates.
class LoadingState extends StatelessWidget {
  const LoadingState({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return _StateLayout(
      liveRegion: true,
      leading: reduced
          ? null
          : ExcludeSemantics(
              child: SizedBox.square(
                dimension: Space.s32,
                child: CircularProgressIndicator(
                  strokeWidth: Sizes.spinnerStroke,
                  color: colors.accent,
                ),
              ),
            ),
      message: message,
    );
  }
}

/// Nothing to show yet. The optional action is the next useful step.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => _StateLayout(
    icon: icon,
    title: title,
    message: message,
    actionLabel: actionLabel,
    onAction: onAction,
  );
}

/// Something failed. Says what and offers the retry.
class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => _StateLayout(
    icon: Icons.error_outline,
    iconColor: context.fincyColors.error,
    title: title,
    message: message,
    actionLabel: actionLabel,
    onAction: onAction,
    liveRegion: true,
  );
}

/// SMS or notification access (Android) or the Shortcuts automation (iOS) is
/// missing. The action takes the user to grant it.
class PermissionState extends StatelessWidget {
  const PermissionState({
    super.key,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => _StateLayout(
    icon: Icons.lock_outline,
    title: title,
    message: message,
    actionLabel: actionLabel,
    onAction: onAction,
  );
}

/// Shared layout: centred, scrolls when text scale or a short screen needs
/// the room.
class _StateLayout extends StatelessWidget {
  const _StateLayout({
    this.icon,
    this.iconColor,
    this.leading,
    this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.liveRegion = false,
  });

  final IconData? icon;
  final Color? iconColor;
  final Widget? leading;
  final String? title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool liveRegion;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        padding: const EdgeInsets.all(Space.s24),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight - Space.s24 * 2),
          child: Center(
            child: Semantics(
              liveRegion: liveRegion,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null)
                    ExcludeSemantics(
                      child: Icon(
                        icon,
                        size: Space.s48,
                        color: iconColor ?? colors.text3,
                      ),
                    ),
                  ?leading,
                  if (icon != null || leading != null)
                    const SizedBox(height: Space.s16),
                  if (title != null) ...[
                    Text(
                      title!,
                      textAlign: TextAlign.center,
                      style: text.titleLarge,
                    ),
                    const SizedBox(height: Space.s8),
                  ],
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: text.bodyMedium!.copyWith(color: colors.text2),
                  ),
                  if (actionLabel != null) ...[
                    const SizedBox(height: Space.s24),
                    FincyButton(label: actionLabel!, onPressed: onAction),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
