import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:go_router/go_router.dart';

import '../../app/async_keep.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/profile_tokens.dart';
import '../../app/theme/rings_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/dot_arc.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/list_row.dart';
import '../../widgets/orb.dart';
import '../../widgets/fincy_refresh.dart';
import '../../widgets/rings.dart';
import '../../widgets/states.dart';
import '../shell/fincy_snack.dart';
import 'profile_providers.dart';

/// The frame of every profile, settings and page screen: a back button, a
/// centred title, an optional [action] on the right, and a scrolling body.
class ProfileFrame extends StatelessWidget {
  const ProfileFrame({
    super.key,
    required this.title,
    this.children = const [],
    this.state,
    this.action,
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
       bottom = null,
       onRefresh = null,
       onHardRefresh = null;

  final String title;
  final List<Widget> children;
  final Widget? state;
  final Widget? action;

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
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.screen,
              vertical: Space.s8,
            ),
            child: Row(
              children: [
                FincyCard(
                  radius: Radii.pill,
                  child: SizedBox.square(
                    dimension: Space.minTarget,
                    child: BackButton(
                      onPressed: () => context.canPop()
                          ? context.pop()
                          : context.go(Routes.home),
                    ),
                  ),
                ),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ),
                action ?? const SizedBox.square(dimension: Space.minTarget),
              ],
            ),
          ),
          Expanded(
            child:
                state ??
                _refreshable(
                  ListView(
                    physics: onRefresh == null
                        ? null
                        : const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      Space.screen,
                      Space.s8,
                      Space.screen,
                      bottom == null
                          ? FincyContentInset.of(context) + Space.s24
                          : Space.s16,
                    ),
                    children: children,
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

/// The Orbit hero of a page: the user's orb inside two rings, at the top of
/// the page (prototype `rings(170..210)`).
class PageHero extends ConsumerWidget {
  const PageHero({
    super.key,
    this.center,
    this.satellites = const [],
    this.size = ProfileTokens.pageRings,
  });

  final Widget? center;
  final List<RingSatellite> satellites;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s16),
      child: Center(
        child: LayoutBuilder(
          builder: (context, box) => Rings(
            size: math.min(box.maxWidth, size),
            ringCount: RingTokens.minCount,
            satellites: satellites,
            center:
                center ??
                Orb(
                  id: 'me',
                  hue: ref.watch(profileProvider).value?.orbHue,
                  size: ProfileTokens.pageOrb,
                  label: l10n.profileOrbLabel,
                ),
          ),
        ),
      ),
    );
  }
}

/// A ring of dots with a big number and a caption inside, at the top of a
/// page (prototype `pgRing`). Decoration: the page prints the same numbers as
/// text, so the ring is hidden from screen readers.
class DotRingHero extends StatelessWidget {
  const DotRingHero({
    super.key,
    required this.total,
    required this.lit,
    required this.value,
    required this.caption,
  });

  final int total;
  final int lit;
  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s16),
      child: Center(
        child: ExcludeSemantics(
          child: Stack(
            alignment: Alignment.center,
            children: [
              DotArc(
                total: total,
                lit: lit,
                teal: lit,
                radius: ProfileTokens.dotRingRadius,
              ),
              SizedBox(
                width: ProfileTokens.dotRingRadius * 1.4,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(value, style: text.displaySmall),
                      Text(
                        caption,
                        style: text.bodySmall!.copyWith(
                          color: context.fincyColors.text3,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A titled group of rows in one glass card, with hairlines between them.
class RowGroup extends StatelessWidget {
  const RowGroup({super.key, this.title, required this.rows});

  final String? title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Padding(
      padding: const EdgeInsets.only(top: Space.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.only(left: Space.s8, bottom: Space.s8),
              child: Semantics(
                header: true,
                child: Text(
                  title!,
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge!.copyWith(color: colors.text3),
                ),
              ),
            ),
          FincyCard(
            padding: const EdgeInsets.symmetric(horizontal: LitTokens.padX),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: colors.line),
                  rows[i],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A setting with a switch: round icon tile, title, a subtitle that wraps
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
                      ExcludeSemantics(
                        child: FincyCard(
                          radius: Radii.pill,
                          child: SizedBox.square(
                            dimension: Sizes.tile,
                            child: Icon(
                              icon,
                              color: colors.text,
                              size: Sizes.tileIcon,
                            ),
                          ),
                        ),
                      ),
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
                                  color: colors.text3,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: Space.s12),
                      Switch(value: value, onChanged: onChanged),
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
                start: Sizes.tile + Space.s12,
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
                      style: text.bodySmall!.copyWith(color: colors.text3),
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
  trailing: Icon(Icons.chevron_right, color: context.fincyColors.text3),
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
