import 'dart:async';
import 'dart:math' as math;

import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/api/api_exception.dart';
import '../../app/format.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/states.dart';
import '../../widgets/app_tile.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/fincy_card.dart';
import '../../app/theme/splits_tokens.dart';
import 'splits_repository.dart';

/// The server refused a split, settlement or group because the person shares
/// no group with the user (403 `not_connected`).
bool isNotConnected(Object e) =>
    e is ApiException && e.status == 403 && e.code == 'not_connected';

/// The server already holds an earlier try of this form, with other content
/// (409 `client_id_reused`): nothing more was saved.
bool isAlreadySaved(Object e) =>
    e is ApiException && e.status == 409 && e.code == 'client_id_reused';

/// The words for a change the server refused because it would put someone who
/// is out of the group in debt there (409 `left_member_owes`, or
/// `deleted_group_owes` where nobody can be added back); null for any other
/// error.
String? outOfGroupMessage(AppLocalizations l10n, Object e) =>
    switch (e is ApiException && e.status == 409 ? e.code : null) {
      'left_member_owes' => l10n.splitsLeftMemberOwes,
      'deleted_group_owes' => l10n.splitsDeletedGroupOwes,
      _ => null,
    };

/// The network state for a failed server part of a screen, in a card of its
/// own, so the device-only part beside it stays on screen.
class ServerPartNotice extends StatelessWidget {
  const ServerPartNotice({
    super.key,
    required this.error,
    required this.onRetry,
  });

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FincyCard(
      child: SizedBox(
        height: Sizes.emptyCardHeight,
        child: networkErrorStateFor(
          error,
          onRetry: onRetry,
          fallbackTitle: l10n.splitsErrorTitle,
          fallbackMessage: l10n.splitsErrorMessage,
        ),
      ),
    );
  }
}

/// The message for [isNotConnected], with a way on: a group of one's own,
/// from which others are invited with a code.
class NotConnectedNotice extends StatelessWidget {
  const NotConnectedNotice({super.key, this.onInvite});

  /// Where the action goes; null opens the New group screen.
  final VoidCallback? onInvite;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            l10n.splitsNotConnected,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium!.copyWith(color: context.fincyColors.error),
          ),
        ),
        const SizedBox(height: Space.s8),
        FincyButton(
          key: const ValueKey('not-connected-invite'),
          label: l10n.splitsNotConnectedAction,
          kind: FincyButtonKind.secondary,
          onPressed: onInvite ?? () => context.push(Routes.groupNew),
        ),
      ],
    );
  }
}

/// Goes back, or to the Splits tab when this screen was opened directly.
void leave(BuildContext context) =>
    context.canPop() ? context.pop() : context.go(Routes.splits);

/// A person's face: their initial in a circle, or a person icon where the
/// caller has no name. Silent to screen readers: the words beside it name them.
class PersonOrb extends StatelessWidget {
  const PersonOrb({
    super.key,
    required this.id,
    this.hue,
    required this.size,
    this.name,
  });

  final String id;

  /// The server's orb hue; no longer drawn.
  final String? hue;
  final double size;
  final String? name;

  @override
  Widget build(BuildContext context) {
    final name = this.name?.trim() ?? '';
    final tile = name.isEmpty
        ? const FincyAppTile.icon(Icons.person_outline_rounded)
        : FincyAppTile.face(name);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: FittedBox(child: tile),
      ),
    );
  }
}

/// The top of the full Splits screens: a back button, an optional action and
/// the large title under them.
class SplitsHeader extends StatelessWidget {
  const SplitsHeader({super.key, required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    void back() => context.canPop() ? context.pop() : context.go(Routes.splits);
    if (title.isNotEmpty) {
      return FincyScreenHeader(
        title: title,
        action: trailing,
        backKey: const ValueKey('splits-back'),
        onBack: back,
        oneLine: true,
      );
    }
    // A page whose art carries its name: only the controls.
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.s8,
        vertical: Space.s8,
      ),
      child: Row(
        children: [
          SizedBox.square(
            key: const ValueKey('splits-back'),
            dimension: Space.minTarget,
            child: BackButton(color: context.fincyColors.text, onPressed: back),
          ),
          const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}

/// What a balance reads as: teal `+` when they owe the user, plain `−` when
/// the user owes, "Settled" at zero.
class BalanceAmount extends StatelessWidget {
  const BalanceAmount(
    this.net, {
    super.key,
    this.size = AmountSize.medium,
    this.alignment = AlignmentDirectional.centerEnd,
  });

  final int net;
  final AmountSize size;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    if (net == 0) {
      return Align(
        alignment: alignment,
        child: Text(
          AppLocalizations.of(context).splitsSettledUp,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium!.copyWith(color: context.fincyColors.text3),
        ),
      );
    }
    return AmountText(
      Paise(net.abs()),
      sign: net > 0 ? AmountSign.income : AmountSign.spend,
      size: size,
      alignment: alignment,
    );
  }
}

/// The caption under a name for a balance.
String balanceCaption(AppLocalizations l10n, int net) => net > 0
    ? l10n.splitsOwesYou
    : net < 0
    ? l10n.splitsYouOweThem
    : l10n.splitsSettledUp;

/// A list row with a leading widget (a face or a tile), title, subtitle and a trailing
/// amount; the row of every Splits list.
class OrbRow extends StatelessWidget {
  const OrbRow({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.actions,
    this.flush = false,
  });

  /// No side padding, for an open list on the page rather than in a card.
  final bool flush;

  /// Screen reader actions on the row's own node.
  final Map<CustomSemanticsAction, VoidCallback>? actions;

  /// None in a list that marks its rows another way.
  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: Space.minTarget),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.s12).add(
          flush
              ? EdgeInsets.zero
              : const EdgeInsets.symmetric(horizontal: LitTokens.padX),
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            // At large text the amount drops under the title, so the title
            // keeps its width instead of wrapping letter by letter.
            final stacked =
                MediaQuery.textScalerOf(context).scale(1) > Sizes.rowStackScale;
            final amount = trailing == null
                ? null
                : ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: box.maxWidth * Sizes.rowTrailingShare,
                    ),
                    child: trailing,
                  );
            return Row(
              children: [
                if (leading != null) ...[
                  ExcludeSemantics(child: leading),
                  const SizedBox(width: Space.s12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: text.titleMedium),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: text.bodySmall!.copyWith(color: colors.text3),
                        ),
                      if (stacked && trailing != null)
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: box.maxWidth),
                          child: trailing,
                        ),
                    ],
                  ),
                ),
                if (!stacked && amount != null) ...[
                  const SizedBox(width: Space.s12),
                  amount,
                ],
              ],
            );
          },
        ),
      ),
    );
    return Semantics(
      container: true,
      button: onTap != null,
      customSemanticsActions: actions,
      child: Material(
        type: MaterialType.transparency,
        child: onTap == null ? row : InkWell(onTap: onTap, child: row),
      ),
    );
  }
}

/// Rows separated by hairlines, inside one glass card.
class RowDivider extends StatelessWidget {
  const RowDivider({super.key});

  @override
  Widget build(BuildContext context) => Divider(
    height: 1,
    thickness: 1,
    indent: Space.s16,
    endIndent: Space.s16,
    color: context.fincyColors.line,
  );
}

/// Children with a hairline between each.
List<Widget> separated(List<Widget> rows) => [
  for (var i = 0; i < rows.length; i++) ...[
    if (i > 0) const RowDivider(),
    rows[i],
  ],
];

/// The first word of a name, for titles that must fit beside the back button.
String firstName(String name) => name.trim().split(RegExp(r'\s+')).first;

/// The most of the screen the pinned actions may take.
const double actionsShare = .5;

/// A full-screen body: [body] scrolls, [actions] stay pinned at the bottom
/// above the gesture bar and the keyboard (inputs and actions at the bottom).
/// Bottom padding keeps the actions off the edge.
class PinnedBody extends StatelessWidget {
  const PinnedBody({
    super.key,
    required this.body,
    required this.actions,
    this.bodySide = Space.screen,
  });

  final Widget body;
  final Widget actions;

  /// The body's side margin: [cardSide] for a body led by a [CardLed].
  final double bodySide;

  /// How far a full silk card stands from the screen edge.
  static const double cardSide = Space.s12;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ScrollEdgeFade(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                bodySide,
                Space.s8,
                bodySide,
                Space.s16,
              ),
              child: body,
            ),
          ),
        ),
        // Capped, so large text on a small phone scrolls the actions
        // instead of overflowing.
        ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * actionsShare,
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              Space.screen,
              Space.s8,
              Space.screen,
              FincyContentInset.of(context) + Space.s16,
            ),
            child: actions,
          ),
        ),
      ],
    );
  }
}

/// Fades the top and bottom edges of the scroll view below it while there is
/// more to scroll that way, so content slides out under the header and the
/// pinned actions instead of being cut at a hard line.
class ScrollEdgeFade extends StatefulWidget {
  const ScrollEdgeFade({super.key, required this.child});

  final Widget child;

  @override
  State<ScrollEdgeFade> createState() => _ScrollEdgeFadeState();
}

class _ScrollEdgeFadeState extends State<ScrollEdgeFade> {
  bool _above = false;
  bool _below = false;

  /// Only the scroll view itself counts, not one nested in it (a text
  /// field scrolls its own line).
  bool _update(ScrollNotification n) => n.depth == 0 && _set(n.metrics);

  bool _set(ScrollMetrics m) {
    final above = m.extentBefore > 0;
    final below = m.extentAfter > 0;
    if (above != _above || below != _below) {
      setState(() {
        _above = above;
        _below = below;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final bg = context.fincyColors.bg;
    final clear = bg.withValues(alpha: 0);
    // Always in the tree: swapping it in and out would rebuild the scroll
    // view and lose its position and the focused field.
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => n.depth == 0 && _set(n.metrics),
      child: NotificationListener<ScrollNotification>(
        onNotification: _update,
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) {
            final edge = bounds.height <= 0
                ? 0.0
                : math.min(.5, Space.s24 / bounds.height);
            return LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_above ? clear : bg, bg, bg, _below ? clear : bg],
              stops: [0, edge, 1 - edge, 1],
            ).createShader(bounds);
          },
          child: widget.child,
        ),
      ),
    );
  }
}

/// Gate content (countdown, block) centred on the screen, scrolling when it
/// outgrows it (large text, small phones).
Widget centredGate(List<Widget> children) => LayoutBuilder(
  builder: (context, box) => SingleChildScrollView(
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: box.maxHeight),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  ),
);

/// What [TicketCountdown] knows: the ticket (null until it arrives), the
/// seconds left, and whether asking for the ticket failed.
typedef TicketCountdownBuilder =
    Widget Function(
      BuildContext context, {
      required String? ticket,
      required int remaining,
      required bool failed,
      required VoidCallback reload,
    });

/// The free-plan wait before the 4th and 5th split of a day (decision #65):
/// asks the server for a ticket, then counts [SplitsTokens.waitSeconds]
/// seconds. The countdown page and the popup share it and supply only layout.
class TicketCountdown extends ConsumerStatefulWidget {
  const TicketCountdown({super.key, required this.builder});

  final TicketCountdownBuilder builder;

  @override
  ConsumerState<TicketCountdown> createState() => _TicketCountdownState();
}

class _TicketCountdownState extends ConsumerState<TicketCountdown> {
  String? _ticket;
  bool _failed = false;
  int _remaining = SplitsTokens.waitSeconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final ticket = await ref.read(splitsRepositoryProvider).ticket();
      if (!mounted) return;
      setState(() {
        _ticket = ticket;
        _remaining = SplitsTokens.waitSeconds;
      });
      // Counted from when the ticket arrived: the server issued it earlier,
      // so it is at least 10 seconds old by the time the button is enabled.
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        setState(() => _remaining--);
        if (_remaining <= 0) timer.cancel();
      });
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    ticket: _ticket,
    remaining: _remaining,
    failed: _failed,
    reload: _load,
  );
}

/// A silk card [PinnedBody.cardSide] from the screen edge, with the rows under
/// it at the screen's usual margin.
class CardLed extends StatelessWidget {
  const CardLed({super.key, required this.card, required this.children});

  final Widget card;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      card,
      Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.screen - PinnedBody.cardSide,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ],
  );
}
