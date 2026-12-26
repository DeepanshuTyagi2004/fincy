import 'dart:math' as math;

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/async_keep.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/asking_card.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/states.dart';
import '../../widgets/step_numeral.dart';
import '../../widgets/swipe_deck.dart';
import '../insights/pattern_rows.dart' show PatternTapTarget;
import 'link_suggestion_card.dart';
import 'linked_group_page.dart';
import 'linked_group_widgets.dart';
import 'linked_providers.dart';

/// Swipe review of the linked-payment suggestions (#127): one card per
/// suggestion with the full group detail, ticks per card. Right clubs the
/// ticked payments (two or more), left keeps the group separate.
///
/// The deck keeps the order of the list as it was when the page opened, so an
/// answer does not reshuffle it; a suggestion that arrives meanwhile joins at
/// the end, one answered elsewhere leaves and a changed one shows as it now is.
class LinkedReviewPage extends ConsumerStatefulWidget {
  const LinkedReviewPage({super.key});

  @override
  ConsumerState<LinkedReviewPage> createState() => _LinkedReviewPageState();
}

/// The least height the counter, the deck and the buttons get; under it the
/// body scrolls.
const _minBodyHeight = 580.0;

class _LinkedReviewPageState extends ConsumerState<LinkedReviewPage> {
  final _controller = SwipeDeckController();

  /// Ticked payment ids by suggestion id; a suggestion not in here has all
  /// its payments ticked.
  final _ticks = ValueNotifier<Map<int, Set<int>>>(const {});
  final _answered = <int>{};

  /// How often a failed save brought a card back, by suggestion id. It is part
  /// of the card's key, as the deck hides a key it has swiped.
  final _returned = <int, int>{};

  /// The suggestion being saved: it keeps its place until the save is done.
  int? _saving;
  List<LinkSuggestion> _deck = const [];
  bool _seeded = false;
  bool _busy = false;
  int _clubbed = 0;
  int _kept = 0;

  @override
  void dispose() {
    _controller.dispose();
    _ticks.dispose();
    super.dispose();
  }

  void _sync(List<LinkSuggestion> current) {
    if (!_seeded) {
      _seeded = true;
      _deck = current;
      return;
    }
    final now = {for (final s in current) s.id: s};
    final known = {for (final s in _deck) s.id};
    _deck = [
      for (final s in _deck)
        if (now[s.id] case final live?)
          live
        else if (s.id == _saving || _answered.contains(s.id))
          s,
      for (final s in current)
        if (!known.contains(s.id)) s,
    ];
  }

  Object _keyOf(LinkSuggestion s) => (s.id, _returned[s.id] ?? 0);

  /// The ticked payments the group still has.
  Set<int> _tickedOf(LinkSuggestion s) {
    final members = {for (final m in s.members) m.id};
    return _ticks.value[s.id]?.intersection(members) ?? members;
  }

  void _setTicks(LinkSuggestion s, Set<int> ids) =>
      _ticks.value = {..._ticks.value, s.id: ids};

  void _toggle(LinkSuggestion s, int id) {
    final ticked = _tickedOf(s);
    _setTicks(
      s,
      ticked.contains(id) ? ({...ticked}..remove(id)) : {...ticked, id},
    );
  }

  void _selectAll(LinkSuggestion s, bool all) =>
      _setTicks(s, all ? {} : {for (final m in s.members) m.id});

  Future<void> _onSwiped(LinkSuggestion s, SwipeDirection dir) async {
    final club = dir == SwipeDirection.right;
    final ids = {..._tickedOf(s)};
    setState(() {
      _busy = true;
      _saving = s.id;
    });
    final ok = await answerLink(
      context,
      ref,
      (e) => club ? e.clubGroup(s.id, memberTxnIds: ids) : e.keepSeparate(s.id),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _saving = null;
      if (ok) {
        _answered.add(s.id);
        club ? _clubbed++ : _kept++;
      } else {
        _returned.update(s.id, (n) => n + 1, ifAbsent: () => 1);
      }
    });
  }

  void _done() => context.canPop() ? context.pop() : context.go(Routes.home);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final all = ref.watch(linkSuggestionsProvider);
    final body = all.whenKept(
      loading: () => LoadingState(message: l10n.homeLoading),
      error: (_, _) => ErrorState(
        title: l10n.homeErrorTitle,
        message: l10n.homeErrorMessage,
        actionLabel: l10n.homeErrorRetry,
        onAction: () => ref.invalidate(linkSuggestionsProvider),
        pinAction: true,
      ),
      data: (current) {
        _sync(current);
        return _deck.isEmpty
            ? EmptyState(
                title: l10n.linkedGroupTitle,
                message: l10n.linkedNoSuggestions,
                actionLabel: l10n.linkedReviewDone,
                onAction: _done,
              )
            : _body(context, l10n);
      },
    );
    return FincyScaffold(
      body: Column(
        children: [
          FincyScreenHeader(title: l10n.linkedReviewTitle),
          Expanded(
            child: Morph(
              fill: true,
              child: KeyedSubtree(key: ValueKey(body.runtimeType), child: body),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, AppLocalizations l10n) {
    final open = [
      for (final s in _deck)
        if (!_answered.contains(s.id)) s,
    ];
    // Big text can leave the deck less than its hint row: below a usable body
    // height the page scrolls rather than squeeze the deck until it overflows.
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        child: SizedBox(
          height: math.max(box.maxHeight, _minBodyHeight),
          child: _column(context, l10n, open),
        ),
      ),
    );
  }

  Widget _column(
    BuildContext context,
    AppLocalizations l10n,
    List<LinkSuggestion> open,
  ) {
    final colors = context.fincyColors;
    final shown = open.isEmpty ? null : _controller.shownOf(open, _keyOf);
    return Column(
      children: [
        Reveal(
          child: open.isEmpty
              ? null
              : Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.screen),
                  child: Semantics(
                    liveRegion: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        StepNumeral(
                          step: _answered.length + 1,
                          total: _deck.length,
                        ),
                        Text(
                          l10n.linkedSetsLeft(_deck.length - _answered.length),
                          style: Theme.of(
                            context,
                          ).textTheme.bodyMedium!.copyWith(color: colors.soft),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
        // Keyed: the counter and the buttons come and go around it, and the
        // deck must keep its own state.
        Expanded(
          key: const ValueKey('review-deck'),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.screen,
              Space.s12,
              Space.screen,
              Space.s12,
            ),
            // Rebuilt on a tick so the Club preview counts the ticked payments.
            child: ValueListenableBuilder(
              valueListenable: _ticks,
              builder: (context, _, _) => AskingStack<LinkSuggestion>(
                height: null,
                controller: _controller,
                items: _deck,
                itemKey: _keyOf,
                laterLabel: l10n.linkedKeepSeparate,
                yesLabel: l10n.linkedCountAsOneHint,
                yesLabelOf: (s) => switch (_tickedOf(s).length) {
                  final n when n >= linkMinChosen => l10n.linkedCountAsOne(n),
                  _ => l10n.linkedCountAsOneHint,
                },
                canSwipe: (s, dir) =>
                    dir == SwipeDirection.left ||
                    _tickedOf(s).length >= linkMinChosen,
                blockedHint: (_, _) => l10n.linkedPickTwoMore,
                onSwiped: _onSwiped,
                // Rebuilt when a flight starts, so the card that comes up is
                // built in full before the answer is written.
                onShownChanged: () => setState(() {}),
                // The leaving card and the one on show are built in full; the
                // card behind them is an empty surface until it moves up.
                cardBuilder: (context, s, _) =>
                    s.id == open.first.id || s.id == shown?.id
                    ? _ReviewCard(
                        suggestion: s,
                        ticks: _ticks,
                        onToggle: (id) => _toggle(s, id),
                        onSelectAll: (all) => _selectAll(s, all),
                      )
                    : const _Surface(child: SizedBox.expand()),
                onEmpty: (context) => EmptyState(
                  icon: Icons.check_circle_outline,
                  title: l10n.linkedReviewDoneTitle,
                  message: l10n.linkedReviewDoneCounts(_clubbed, _kept),
                  actionLabel: l10n.linkedReviewDone,
                  onAction: _done,
                ),
              ),
            ),
          ),
        ),
        Reveal(child: open.isEmpty ? null : _buttons(l10n, open.first)),
      ],
    );
  }

  Widget _buttons(AppLocalizations l10n, LinkSuggestion top) =>
      ValueListenableBuilder(
        valueListenable: _ticks,
        builder: (context, _, _) {
          final count = _tickedOf(top).length;
          final canClub = count >= linkMinChosen;
          return LinkedBottomBar(
            ghost: LinkedOutlineButton(
              key: const ValueKey('review-keep'),
              label: l10n.linkedKeepSeparate,
              onTap: _busy
                  ? null
                  : () => _controller.swipe(SwipeDirection.left),
            ),
            primary: LinkedSilverButton(
              key: const ValueKey('review-club'),
              label: canClub
                  ? l10n.linkedCountAsOne(count)
                  : l10n.linkedPickTwoMore,
              onTap: canClub && !_busy
                  ? () => _controller.swipe(SwipeDirection.right)
                  : null,
            ),
          );
        },
      );
}

/// One suggestion in full: the hero, totals, a Select all toggle and every
/// payment with its tick, in a lit card that scrolls when the list is long.
class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.suggestion,
    required this.ticks,
    required this.onToggle,
    required this.onSelectAll,
  });

  final LinkSuggestion suggestion;
  final ValueListenable<Map<int, Set<int>>> ticks;
  final ValueChanged<int> onToggle;
  final ValueChanged<bool> onSelectAll;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final s = suggestion;
    return _Surface(
      child: SizedBox.expand(
        child: ValueListenableBuilder(
          valueListenable: ticks,
          builder: (context, map, _) {
            final chosen = map[s.id] ?? {for (final m in s.members) m.id};
            final included = [
              for (final m in s.members)
                if (chosen.contains(m.id)) m,
            ];
            final all = included.length == s.members.length;
            final toggle = all ? l10n.linkedDeselectAll : l10n.linkedSelectAll;
            return SingleChildScrollView(
              padding: const EdgeInsets.all(Space.s16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LinkedSummary(group: s, included: included),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          l10n.linkedPaymentsIn,
                          style: Theme.of(
                            context,
                          ).textTheme.bodySmall!.copyWith(color: colors.text3),
                        ),
                      ),
                      const SizedBox(width: Space.s8),
                      Flexible(
                        child: PatternTapTarget(
                          key: const ValueKey('review-select-all'),
                          label: toggle,
                          onTap: () => onSelectAll(all),
                          child: Text(
                            toggle,
                            style: Theme.of(context).textTheme.labelLarge!
                                .copyWith(
                                  color: colors.text,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Space.s8),
                  for (final m in s.members)
                    Padding(
                      padding: const EdgeInsets.only(bottom: Space.s8),
                      child: LinkedPaymentRow(
                        key: ValueKey('review-member-${s.id}-${m.id}'),
                        entry: m,
                        title: linkedPaymentTitle(l10n, m, s.counterparty),
                        ticked: chosen.contains(m.id),
                        onToggle: () => onToggle(m.id),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The outlined card of the deck: opaque, so the one behind stays hidden.
class _Surface extends StatelessWidget {
  const _Surface({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Material(
      color: colors.page,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.card),
        side: BorderSide(color: colors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}
