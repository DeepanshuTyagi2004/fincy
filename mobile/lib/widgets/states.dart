import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/api/api_exception.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_type.dart';
import '../app/theme/frame_tokens.dart';
import '../app/theme/tokens.dart';
import '../l10n/gen/app_localizations.dart';
import 'fincy_button.dart';
import 'fincy_scaffold.dart';
import 'fincy_wave.dart';

/// Shows the wait: the loading wave over its message. Under reduced motion the
/// wave gives way to the message alone, so nothing animates.
class LoadingState extends StatelessWidget {
  const LoadingState({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return _StateLayout(
      liveRegion: true,
      posterTitle: AppLocalizations.of(context).stateLoadingTitle,
      wave: !MediaQuery.disableAnimationsOf(context),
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

  /// The action is running: the wave shows.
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

  /// An action is running: both buttons are disabled and the wave shows.
  final bool busy;

  /// The caller already stands this state on the floating nav.
  final bool pinAction;

  @override
  Widget build(BuildContext context) => _StateLayout(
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
    pinAction: pinAction,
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

/// Shared layout, the poster: big words at the top, the reason and the buttons
/// at the foot. It scrolls when text scale or a short screen needs the room,
/// and in a slot with no height of its own (a sheet, a list) it just stacks.
class _StateLayout extends StatelessWidget {
  const _StateLayout({
    this.icon,
    this.iconColor,
    this.title,
    this.posterTitle,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
    this.busy = false,
    this.wave = false,
    this.liveRegion = false,
    this.pinAction = false,
  });

  final IconData? icon;
  final Color? iconColor;
  final String? title;

  /// Words shown only where there is room for a poster.
  final String? posterTitle;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final bool busy;
  final bool wave;
  final bool liveRegion;

  /// The caller already stands this state on the floating nav, so only the
  /// home indicator is left to clear.
  final bool pinAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return LayoutBuilder(
      builder: (context, box) {
        final bounded = box.hasBoundedHeight;
        final big = bounded && box.maxHeight >= FrameTokens.posterRoom;
        // In a short slot (a card, a list) everything draws close together
        // so the buttons stay in view; a full screen clears the floating nav
        // and the home indicator.
        final tight = bounded && !big;
        final gap = tight ? Space.s8 : Space.s24;
        final foot = !big
            ? gap
            : math.max(
                Space.s24,
                pinAction
                    ? MediaQuery.paddingOf(context).bottom
                    : FincyContentInset.of(context),
              );
        final padding = EdgeInsets.fromLTRB(
          Space.screen,
          gap,
          Space.screen,
          foot,
        );
        final words = title ?? (big ? posterTitle : null);
        final head = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (icon != null)
              Padding(
                padding: EdgeInsets.only(bottom: tight ? Space.s4 : Space.s16),
                child: ExcludeSemantics(
                  child: Icon(
                    icon,
                    size: tight ? Space.s24 : Space.s32,
                    color: iconColor ?? colors.text,
                  ),
                ),
              ),
            if (words != null)
              Semantics(
                header: true,
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: FrameTokens.posterMaxScale,
                  child: Text(
                    words,
                    style: (big ? _posterStyle : FincyType.say26).copyWith(
                      color: colors.text,
                    ),
                  ),
                ),
              ),
          ],
        );
        final tail = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (wave || (busy && !MediaQuery.disableAnimationsOf(context))) ...[
              const FincyWave(),
              const SizedBox(height: Space.s16),
            ],
            Text(
              message,
              style: FincyType.body.copyWith(color: colors.text),
            ),
            if (actionLabel != null) ...[
              SizedBox(height: tight ? Space.s12 : Space.s24),
              SizedBox(
                width: double.infinity,
                child: FincyButton(label: actionLabel!, onPressed: onAction),
              ),
            ],
            if (secondaryLabel != null) ...[
              const SizedBox(height: Space.s8),
              SizedBox(
                width: double.infinity,
                child: FincyButton(
                  label: secondaryLabel!,
                  onPressed: onSecondary,
                  kind: FincyButtonKind.secondary,
                ),
              ),
            ],
          ],
        );
        return SingleChildScrollView(
          padding: padding,
          child: ConstrainedBox(
            // Fills a bounded parent so the foot reaches the bottom; never
            // negative (a short slot, e.g. under the keyboard).
            constraints: BoxConstraints(
              minWidth: double.infinity,
              minHeight: bounded
                  ? math.max(0, box.maxHeight - padding.vertical)
                  : 0,
            ),
            child: Semantics(
              liveRegion: liveRegion,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  head,
                  Padding(
                    padding: EdgeInsets.only(top: gap),
                    child: tail,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static final _posterStyle = FincyType.sized(FincyType.say48, _posterSize)
      .copyWith(
        letterSpacing: FrameTokens.posterTracking * _posterSize,
      );
  static const _posterSize = FrameTokens.posterSize;
}
