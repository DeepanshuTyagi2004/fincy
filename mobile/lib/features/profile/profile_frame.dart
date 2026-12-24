import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:go_router/go_router.dart';

import '../../app/async_keep.dart';
import '../../app/providers.dart';
import '../../app/theme/control_tokens.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/morph.dart';
import '../../widgets/app_tile.dart';
import '../../widgets/cover_card.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/list_row.dart';
import '../../widgets/locked_card.dart';
import '../../widgets/fincy_refresh.dart';
import '../../widgets/fincy_toggle.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/section_header.dart';
import '../../widgets/silk_panel.dart';
import '../../widgets/states.dart';
import '../shell/fincy_snack.dart';
import 'profile_providers.dart';

/// The frame of every profile, settings and page screen: the shared screen
/// header with an optional [action], and a scrolling body.
class ProfileFrame extends StatelessWidget {
  const ProfileFrame({
    super.key,
    required this.title,
    this.children = const [],
    this.state,
    this.action,
    this.banner,
    this.bottom,
    this.onRefresh,
    this.onHardRefresh,
  });

  /// A frame whose whole body is one state (loading or error).
  const ProfileFrame.state({
    super.key,
    required this.title,
    required this.state,
  }) : children = const [],
       action = null,
       banner = null,
       bottom = null,
       onRefresh = null,
       onHardRefresh = null;

  final String title;
  final List<Widget> children;
  final Widget? state;
  final Widget? action;

  /// Full width under the header, above the scrolling body.
  final Widget? banner;

  /// Pinned under the scrolling body (the page's main action), above the
  /// gesture bar and the keyboard.
  final Widget? bottom;

  /// Pull to refresh on the body (#115), for a top-level screen.
  final RefreshCallback? onRefresh;

  /// Deep pull: the whole-inbox read (#124). Used with [onRefresh].
  final RefreshCallback? onHardRefresh;

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return FincyScaffold(
      body: Column(
        children: [
          FincyScreenHeader(title: title, action: action),
          ?banner,
          Expanded(
            child:
                // Loading, an error and the list fade over each other.
                Morph(
                  fill: true,
                  child: KeyedSubtree(
                    key: ValueKey(state?.runtimeType ?? ListView),
                    child:
                        state ??
                        _refreshable(
                          ListView(
                            physics: onRefresh == null
                                ? null
                                : const AlwaysScrollableScrollPhysics(),
                            padding: EdgeInsets.fromLTRB(
                              Space.s12,
                              Space.s8,
                              Space.s12,
                              bottom == null
                                  ? FincyContentInset.of(context) + Space.s24
                                  : Space.s16,
                            ),
                            children: besideCards(children),
                          ),
                        ),
                  ),
                ),
          ),
          if (bottom != null)
            FincyBottomBar(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  Space.screen,
                  Space.s8,
                  Space.screen,
                  keyboard
                      ? Space.s16
                      : MediaQuery.paddingOf(context).bottom + Space.s16,
                ),
                child: bottom,
              ),
            ),
        ],
      ),
    );
  }

  Widget _refreshable(Widget body) {
    final onRefresh = this.onRefresh;
    return onRefresh == null
        ? body
        : FincyRefresh(
            onRefresh: onRefresh,
            onHardRefresh: onHardRefresh,
            child: body,
          );
  }
}

/// A widget that holds a card: it takes the card's margin in [besideCards].
class EdgeCard extends StatelessWidget {
  const EdgeCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// For a list padded [Space.s12] at the sides: cards keep that margin,
/// everything else is brought in to [Space.screen].
List<Widget> besideCards(List<Widget> children) => [
  for (final child in children)
    child is EdgeCard ||
            child is CoverCard ||
            child is SilkPanel ||
            child is LockedCard
        ? child
        : Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.screen - Space.s12,
            ),
            child: child,
          ),
];

/// A titled group of open rows with hairlines between them.
class RowGroup extends StatelessWidget {
  const RowGroup({super.key, this.title, required this.rows});

  final String? title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final line = context.fincyColors.line;
    return Padding(
      padding: const EdgeInsets.only(top: Space.s24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            SectionHeader(title: title!),
            const SizedBox(height: Space.s8),
          ],
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, color: line),
            rows[i],
          ],
        ],
      ),
    );
  }
}

/// A setting with a switch: icon tile, title, a subtitle that wraps
/// (never cut off), and the switch. Tapping anywhere on the row flips it.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
    this.onAction,
    this.extraSubtitle,
    this.extraAction,
    this.onExtraAction,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String? subtitle;

  /// An optional text action under the subtitle (not part of the switch).
  final String? action;
  final VoidCallback? onAction;

  /// A second need, shown under the first with its own action.
  final String? extraSubtitle;
  final String? extraAction;
  final VoidCallback? onExtraAction;
  final bool value;

  /// Null while the value is still loading: the switch shows disabled.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final hasMore = action != null || extraSubtitle != null;
    // At large text the "Off On" words go under the title, which keeps the row.
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) >= TextScaling.stackButtons;
    final toggle = FincyToggle(value: value, onChanged: onChanged, label: '');
    // The actions sit outside the merged switch node: a screen reader reaches
    // each one as its own button and the switch's label never says "Allow".
    return Material(
      type: MaterialType.transparency,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: InkWell(
              onTap: onChanged == null ? null : () => onChanged!(!value),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: Space.minTarget),
                child: Padding(
                  padding: hasMore
                      ? const EdgeInsets.only(top: Space.s12)
                      : const EdgeInsets.symmetric(vertical: Space.s12),
                  child: Row(
                    children: [
                      FincyAppTile.icon(icon),
                      const SizedBox(width: Space.s12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: text.titleMedium),
                            if (subtitle != null)
                              Text(
                                subtitle!,
                                style: text.bodySmall!.copyWith(
                                  color: colors.soft,
                                ),
                              ),
                            if (stacked) toggle,
                          ],
                        ),
                      ),
                      if (!stacked) ...[
                        const SizedBox(width: Space.s12),
                        toggle,
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (hasMore)
            Padding(
              // Under the text, past the icon tile.
              padding: const EdgeInsetsDirectional.only(
                start: ControlTokens.tile + ControlTokens.rowGap,
                bottom: Space.s12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (action != null)
                    _action(
                      const ValueKey('switch-row-action'),
                      action!,
                      onAction,
                    ),
                  if (extraSubtitle != null)
                    Text(
                      extraSubtitle!,
                      style: text.bodySmall!.copyWith(color: colors.soft),
                    ),
                  if (extraAction != null)
                    _action(
                      const ValueKey('switch-row-extra-action'),
                      extraAction!,
                      onExtraAction,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _action(Key key, String label, VoidCallback? onPressed) => TextButton(
    key: key,
    onPressed: onPressed,
    style: TextButton.styleFrom(
      minimumSize: const Size(0, Space.minTarget),
      padding: EdgeInsets.zero,
    ),
    child: Text(label),
  );
}

/// A phone number as people write it: `+91 98765 43210` for an Indian
/// number, anything else unchanged.
String displayPhone(String phone) {
  final m = RegExp(r'^\+91(\d{5})(\d{5})$').firstMatch(phone);
  return m == null ? phone : '+91 ${m[1]} ${m[2]}';
}

/// A row that opens another screen.
Widget navRow(
  BuildContext context, {
  required IconData icon,
  required String title,
  String? subtitle,
  required String route,
}) => ListRow(
  icon: icon,
  title: title,
  subtitle: subtitle,
  chevron: true,
  onTap: () => context.push(route),
);

/// Loading, error (with retry) or [builder] for an async value, inside a
/// frame titled [title].
Widget asyncFrame<T>(
  BuildContext context,
  WidgetRef ref, {
  required String title,
  required ProviderBase<AsyncValue<T>> provider,
  required Widget Function(T data) builder,
}) {
  final l10n = AppLocalizations.of(context);
  return ref
      .watch(provider)
      .whenKept(
        data: builder,
        loading: () => ProfileFrame.state(
          title: title,
          state: LoadingState(message: l10n.profileLoading),
        ),
        error: (_, _) => ProfileFrame.state(
          title: title,
          state: ErrorState(
            title: l10n.profileLoadErrorTitle,
            message: l10n.profileLoadErrorMessage,
            actionLabel: l10n.profileRetry,
            onAction: () => ref.invalidate(provider),
          ),
        ),
      );
}

/// What stands in for on-device figures that cannot show yet, or null when
/// they can: the ledger is loaded and it is not the first read (#95; later
/// reads keep the settled snapshot, #115). Never waits for the backend.
Widget? onDeviceWait(BuildContext context, WidgetRef ref) {
  final l10n = AppLocalizations.of(context);
  final ledger = ref.watch(ledgerProvider);
  final firstRead = ref.watch(firstReadProvider);
  if (ledger.hasError) {
    return ErrorState(
      title: l10n.profileLoadErrorTitle,
      message: l10n.profileLoadErrorMessage,
      actionLabel: l10n.profileRetry,
      onAction: () => ref.invalidate(ledgerProvider),
    );
  }
  return !firstRead && ledger.hasValue ? null : const ReadingState();
}

/// Runs [action]; on failure shows a short message and returns false. The
/// message goes to [onError] when given (for a screen with pinned actions,
/// which a snackbar would cover); otherwise to a floating snackbar.
Future<bool> runGuarded(
  BuildContext context,
  Future<void> Function() action, {
  void Function(String message)? onError,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context);
  try {
    await action();
    return true;
  } on Object catch (e) {
    final message = e is ReauthNeedsPhone
        ? l10n.profileReauthPhone
        : l10n.profileActionFailed;
    if (onError != null) {
      onError(message);
    } else {
      showFincySnack(messenger, message);
    }
    return false;
  }
}
