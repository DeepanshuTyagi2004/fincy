import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/api/api_exception.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/tokens.dart';
import '../l10n/gen/app_localizations.dart';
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
    this.secondaryLabel,
    this.onSecondary,
    this.busy = false,
  });

  final String title;
  final String message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  /// The action is running: a spinner shows.
  final bool busy;

  @override
  Widget build(BuildContext context) => _StateLayout(
    icon: icon,
    title: title,
    message: message,
    actionLabel: actionLabel,
    onAction: onAction,
    secondaryLabel: secondaryLabel,
    onSecondary: onSecondary,
    busy: busy,
  );
}

/// Something failed. Says what and offers the retry, and optionally a second,
/// quieter way out ([secondaryLabel] with [onSecondary], both or neither).
class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
    this.secondaryLabel,
    this.onSecondary,
    this.busy = false,
    this.pinAction = false,
  }) : assert((secondaryLabel == null) == (onSecondary == null));

  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  /// An action is running: both buttons are disabled and a spinner shows.
  final bool busy;

  /// For a state that fills the screen: the buttons sit at the bottom, the
  /// message stays centred above them.
  final bool pinAction;

  @override
  Widget build(BuildContext context) => _StateLayout(
    pinAction: pinAction,
    icon: Icons.error_outline,
    iconColor: context.fincyColors.error,
    title: title,
    message: message,
    actionLabel: actionLabel,
    onAction: busy ? null : onAction,
    secondaryLabel: secondaryLabel,
    onSecondary: busy ? null : onSecondary,
    busy: busy,
    liveRegion: true,
  );
}

/// A backend-only value cannot be shown because the phone has no connection.
class OfflineState extends StatelessWidget {
  const OfflineState({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _StateLayout(
      icon: Icons.wifi_off_rounded,
      title: l10n.stateOfflineTitle,
      message: l10n.stateOfflineMessage,
      actionLabel: l10n.stateRetry,
      onAction: onRetry,
      liveRegion: true,
    );
  }
}

/// A backend-only value cannot be shown because Fincy's servers failed or
/// timed out while the phone is online.
class UnreachableState extends StatelessWidget {
  const UnreachableState({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _StateLayout(
      icon: Icons.cloud_off_rounded,
      title: l10n.stateUnreachableTitle,
      message: l10n.stateUnreachableMessage,
      actionLabel: l10n.stateRetry,
      onAction: onRetry,
      liveRegion: true,
    );
  }
}

/// Stands in for an on-device total while the ledger is still being read, so
/// a half-counted figure is never shown. No action: it ends by itself.
class ReadingState extends StatelessWidget {
  const ReadingState({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _StateLayout(
      icon: Icons.hourglass_top_rounded,
      title: l10n.stateReadingTitle,
      message: l10n.stateReadingMessage,
      liveRegion: true,
    );
  }
}

/// The state for a failed backend load: "No internet" when the phone is
/// offline, "Can't reach Fincy" when the server failed or timed out, and an
/// [ErrorState] with the caller's words for anything else (a 401, a 404, a
/// parse failure).
Widget networkErrorStateFor(
  Object error, {
  required VoidCallback onRetry,
  required String fallbackTitle,
  required String fallbackMessage,
}) {
  if (error is ApiException) {
    switch (error.kind) {
      case ApiErrorKind.offline:
        return OfflineState(onRetry: onRetry);
      case ApiErrorKind.unreachable:
        return UnreachableState(onRetry: onRetry);
      case ApiErrorKind.other:
        break;
    }
  }
  return Builder(
    builder: (context) => ErrorState(
      title: fallbackTitle,
      message: fallbackMessage,
      actionLabel: AppLocalizations.of(context).stateRetry,
      onAction: onRetry,
    ),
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

/// Two buttons side by side, stacked at large text sizes.
class ButtonPair extends StatelessWidget {
  const ButtonPair({super.key, required this.secondary, required this.primary});

  final Widget secondary;
  final Widget primary;

  @override
  Widget build(BuildContext context) => stackButtons(context)
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            secondary,
            const SizedBox(height: Space.s12),
            primary,
          ],
        )
      : Row(
          children: [
            Expanded(child: secondary),
            const SizedBox(width: Space.s12),
            Expanded(child: primary),
          ],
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
    this.secondaryLabel,
    this.onSecondary,
    this.busy = false,
    this.liveRegion = false,
    this.pinAction = false,
  });

  final IconData? icon;
  final Color? iconColor;
  final Widget? leading;
  final String? title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final bool busy;
  final bool liveRegion;
  final bool pinAction;

  Widget? _actions() {
    if (actionLabel == null) return null;
    if (secondaryLabel == null) {
      return FincyButton(label: actionLabel!, onPressed: onAction);
    }
    return ButtonPair(
      secondary: FincyButton(
        label: secondaryLabel!,
        onPressed: onSecondary,
        kind: FincyButtonKind.secondary,
      ),
      primary: FincyButton(label: actionLabel!, onPressed: onAction),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final actions = _actions();
    return LayoutBuilder(
      builder: (context, box) {
        final pinned = pinAction && actions != null && box.hasBoundedHeight;
        if (!pinned) return _body(context, colors, text, box, actions);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, rest) =>
                    _body(context, colors, text, rest, null),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.screen,
                Space.s8,
                Space.screen,
                Space.s16,
              ),
              child: actions,
            ),
          ],
        );
      },
    );
  }

  /// The centred message, with [actions] under it when they are not pinned.
  Widget _body(
    BuildContext context,
    FincyColors colors,
    TextTheme text,
    BoxConstraints box,
    Widget? actions,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(Space.s24),
      child: ConstrainedBox(
        // Fills a bounded parent so the content centres; never negative
        // (a short slot, e.g. under the keyboard) and never infinite.
        constraints: BoxConstraints(
          minHeight: box.hasBoundedHeight
              ? math.max(0, box.maxHeight - Space.s24 * 2)
              : 0,
        ),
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
                if (busy && !MediaQuery.disableAnimationsOf(context)) ...[
                  const SizedBox(height: Space.s16),
                  ExcludeSemantics(
                    child: SizedBox.square(
                      dimension: Sizes.spinner,
                      child: CircularProgressIndicator(
                        strokeWidth: Sizes.spinnerStroke,
                        color: colors.accent,
                      ),
                    ),
                  ),
                ],
                if (actions != null) ...[
                  const SizedBox(height: Space.s24),
                  actions,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
