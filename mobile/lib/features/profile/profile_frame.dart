import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/glass_panel.dart';
import '../../widgets/list_row.dart';
import '../../widgets/states.dart';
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
  });

  /// A frame whose whole body is one state (loading or error).
  const ProfileFrame.state({
    super.key,
    required this.title,
    required this.state,
  }) : children = const [],
       action = null;

  final String title;
  final List<Widget> children;
  final Widget? state;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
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
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.glass,
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.glassLine),
                  ),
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
                ListView(
                  padding: EdgeInsets.fromLTRB(
                    Space.screen,
                    Space.s8,
                    Space.screen,
                    FincyContentInset.of(context) + Space.s24,
                  ),
                  children: children,
                ),
          ),
        ],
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
          GlassPanel(
            padding: const EdgeInsets.symmetric(horizontal: Space.s16),
            child: Column(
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
      .when(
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

/// Runs [action]; on failure shows a short message and returns false.
Future<bool> runGuarded(
  BuildContext context,
  Future<void> Function() action,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context);
  try {
    await action();
    return true;
  } on Object catch (e) {
    final message = e is ReauthNeedsPhone
        ? l10n.profileReauthPhone
        : l10n.profileActionFailed;
    messenger.showSnackBar(SnackBar(content: Text(message)));
    return false;
  }
}
