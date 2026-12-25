import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';

import '../../app/format.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_calc.dart';
import '../../widgets/amount_calculator.dart';
import '../../widgets/amount_pad.dart';
import '../../widgets/fincy_check.dart';
import '../../widgets/fincy_chip.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/fincy_segmented.dart';
import '../../widgets/morph.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart' show ButtonPair;
import '../../widgets/screen_header.dart';
import 'split_math.dart';
import 'split_how_quick.dart';
import 'split_plan.dart';
import 'splits_widgets.dart' show OrbRow, PersonOrb, separated;

/// One person in the How to split step. `people[0]` is you ('me').
class SplitHowPerson {
  const SplitHowPerson({
    required this.id,
    required this.name,
    required this.onFincy,
    this.hue,
  });

  final String id;
  final String name;
  final String? hue;

  /// A split saves only once everyone in it is on Fincy.
  final bool onFincy;
}

/// The "how" row text: "Paid by you · split equally" and the like.
String splitHowSummary(
  AppLocalizations l10n,
  SplitPlan plan,
  List<SplitHowPerson> people,
) {
  if (plan.payerId == 'me' && plan.type == SplitType.equal) {
    return l10n.splitHowYouEqually;
  }
  final payer = people.where((p) => p.id == plan.payerId && p.id != 'me');
  final name = payer.isEmpty ? l10n.splitPayerYou : payer.first.name;
  final type = switch (plan.type) {
    SplitType.equal => l10n.splitTypeEqually,
    SplitType.exact => l10n.splitTypeExact,
    SplitType.percent => l10n.splitTypePercent,
    SplitType.shares => l10n.splitTypeShares,
    SplitType.adjust => l10n.splitTypeAdjust,
  };
  return l10n.splitHowSummary(name, type);
}

String _rupees(int paise) => formatRupees(Paise(paise.abs()));

/// Why a plan cannot be saved yet, in the unit of its type ("₹100 left",
/// "20% over"); null when the shares add up. Shared by the How step, the
/// popup's pinned line and the page's footer.
String? splitStatusText(AppLocalizations l10n, SplitCalc calc, SplitType type) {
  if (calc.shares != null) return null;
  if (calc.negative) return l10n.splitBelowZero;
  if (calc.tooSmall) return l10n.splitShareTooSmall(_rupees(minSplitPaise));
  return switch (calc.unit) {
    SplitUnit.none => l10n.splitNeedShare,
    SplitUnit.paise when type == SplitType.equal => l10n.splitNeedShare,
    SplitUnit.paise =>
      calc.left > 0
          ? l10n.splitLeftPaise(formatTypedRupees(Paise(calc.left)))
          : l10n.splitOverPaise(formatTypedRupees(Paise(-calc.left))),
    SplitUnit.basisPoints =>
      calc.left > 0
          ? l10n.splitLeftPercent(paiseToInput(calc.left))
          : l10n.splitOverPercent(paiseToInput(-calc.left)),
  };
}

/// What a valid split comes to for the user: what each pays (equal split
/// you paid), what you get back, what you owe the payer, or that you are not
/// in it. [shares] has the user first.
String splitSummaryLine(
  AppLocalizations l10n, {
  required int total,
  required List<int> shares,
  required SplitPlan plan,
}) {
  final mine = shares[0];
  if (plan.payerId != 'me') {
    return mine > 0
        ? l10n.splitOweLine(_rupees(mine))
        : l10n.splitNotInSplitLine;
  }
  if (plan.type != SplitType.equal) {
    return l10n.splitGetBackLine(_rupees(total - mine));
  }
  final parts = [
    for (final s in shares)
      if (s > 0) s,
  ];
  final least = parts.reduce((a, b) => a < b ? a : b);
  // Some pay a paisa more when the total does not divide evenly.
  final line = parts.every((p) => p == least)
      ? l10n.splitEachLine
      : l10n.splitEachAboutLine;
  return line(parts.length, _rupees(least));
}

/// Who paid and how it is split: equally, by exact amounts, percentages,
/// shares or adjustments. A split of two starts as four statements and a
/// button for the rest.
/// An amount is typed on the pinned pad: a tap on a person's amount opens it
/// with everyone in a strip above. Pure UI over its props; [onDone] returns the plan. It reads [plan] and
/// [people] once: the host remounts it with a new key when they change.
/// [total] is read on every build.
class SplitHow extends StatefulWidget {
  const SplitHow({
    super.key,
    required this.total,
    required this.people,
    required this.plan,
    required this.onDone,
    this.compute,
    this.onBack,
    this.onChanged,
  });

  /// Paise to split.
  final int total;
  final List<SplitHowPerson> people;
  final SplitPlan plan;
  final ValueChanged<SplitPlan> onDone;

  /// The shares of a plan; [computeSplit] when null. An edit passes its own,
  /// which allows the small shares an older split already has (#257).
  final SplitCalc Function(SplitPlan plan)? compute;

  /// Null where the host already has its own back button.
  final VoidCallback? onBack;

  /// Every change, so a host that replaces this step keeps what was typed;
  /// [padOpen] says that Back closes the number pad here first.
  final void Function(SplitPlan plan, bool padOpen)? onChanged;

  @override
  State<SplitHow> createState() => _SplitHowState();
}

const _types = SplitType.values;

/// A share weight has at most this many digits, so `total * weight` cannot
/// overflow when the split is apportioned.
const _maxShareDigits = 6;

class _SplitHowState extends State<SplitHow> {
  late SplitPlan _plan = widget.plan;

  /// Inputs of the tabs left behind, so coming back restores them.
  late final _kept = <SplitType, (Map<String, int>, Set<String>)>{};

  /// A split of two starts as four statements; the rest shows on "Show more
  /// options", or at once when the plan is none of the four.
  late var _more =
      widget.people.length != 2 ||
      (_plan.owedBy == null &&
          (_plan.type != SplitType.equal || _plan.out.isNotEmpty));

  /// The people on the pad's screen, brought into view with the amount.
  final _padTop = GlobalKey();

  /// The person whose amount is on the pad, and what has been typed there.
  String? _padFor;
  var _calc = AmountCalc();

  /// Adjust only: the typed amount is taken off the share.
  var _less = false;

  List<String> get _ids => [for (final p in widget.people) p.id];

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    widget.onChanged?.call(_plan, _padFor != null);
  }

  /// What exact and percent inputs add up to (paise or basis points); null
  /// for the tabs that have no target and so no lock.
  int? get _target => switch (_plan.type) {
    SplitType.exact => widget.total,
    SplitType.percent => 10000,
    _ => null,
  };

  void _setInput(String id, int value) => setState(() {
    final inputs = {..._plan.inputs, id: value};
    final typed = {..._plan.typed, id};
    _rebalance(inputs, typed);
    _plan = _plan.copyWith(inputs: inputs, typed: typed);
  });

  /// Hands what the [typed] rows leave of the target to the rest,
  /// in proportion to what they hold now (equally when
  /// they hold nothing). Over the target they all drop to 0, so the meter
  /// shows the excess. With every row typed nothing moves. Writes [inputs].
  void _rebalance(Map<String, int> inputs, Set<String> typed) {
    final target = _target;
    final free = [
      for (final id in _ids)
        if (!typed.contains(id)) id,
    ];
    if (target == null || free.isEmpty) return;
    final fixed = [
      for (final id in _ids)
        if (!free.contains(id)) inputs[id] ?? 0,
    ].fold(0, (a, b) => a + b);
    final held = [for (final id in free) inputs[id] ?? 0];
    final weights = held.every((v) => v == 0)
        ? [for (final _ in held) 1]
        : held;
    final parts = apportion(target > fixed ? target - fixed : 0, weights);
    for (var i = 0; i < free.length; i++) {
      inputs[free[i]] = parts[i];
    }
  }

  /// "Share the rest": [id] goes back to taking what the typed ones leave.
  void _free(String id) => setState(() {
    final typed = {..._plan.typed}..remove(id);
    // The untyped rows share what is left equally.
    final inputs = {..._plan.inputs}..removeWhere((k, _) => !typed.contains(k));
    _rebalance(inputs, typed);
    _plan = _plan.copyWith(inputs: inputs, typed: typed);
    _load(id);
  });

  void _clearTyped() => setState(() {
    final inputs = <String, int>{};
    _rebalance(inputs, const {});
    _plan = _plan.copyWith(inputs: inputs, typed: const {});
  });

  /// Puts [id]'s amount on the pad: the next digit replaces it.
  void _load(String id) {
    // An equal split has no typed inputs: the pad starts from the share.
    int shared() {
      final shares = computeSplit(
        total: widget.total,
        ids: _ids,
        plan: _plan,
        allowSmall: true,
      ).shares;
      return shares == null ? 0 : shares[_ids.indexOf(id)];
    }

    final value = _plan.type == SplitType.equal
        ? shared()
        : (_plan.inputs[id] ?? 0);
    _padFor = id;
    _less = value < 0;
    _calc = AmountCalc(
      initialPaise: _plan.type == SplitType.shares ? value * 100 : value.abs(),
    );
  }

  void _openPad(String id) {
    setState(() => _load(id));
    _showPad();
  }

  /// The step may be scrolled down when the pad opens: brings the amount and
  /// the pad under it into view.
  void _showPad() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final top = _padTop.currentContext;
    if (top == null) return;
    Scrollable.ensureVisible(
      top,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : FincyDurations.m,
      curve: FincyCurves.standard,
    );
  });

  /// The first key typed over an equal split makes it an exact one, starting
  /// from what each had.
  void _leaveEqual() {
    final shares = computeSplit(
      total: widget.total,
      ids: _ids,
      plan: _plan,
      allowSmall: true,
    ).shares;
    _switchType(SplitType.exact);
    _plan = _plan.copyWith(
      inputs: {
        if (shares != null)
          for (final (i, id) in _ids.indexed) id: shares[i],
      },
      typed: const {},
    );
  }

  /// The pad holds a sum that is not an amount. Zero is one here: it takes
  /// that person out of the money.
  bool get _padBad => !_calc.isEmpty && _calc.paise == null && !_padZero;

  bool get _padZero =>
      _calc.error == AmountError.notPositive && _calc.totalPaise == 0;

  void _press(String key) {
    final next = _calc.press(key);
    if (identical(next, _calc)) return;
    // Shares are whole counts.
    if (_plan.type == SplitType.shares &&
        (key == '.' ||
            '${(next.paise ?? 0) ~/ 100}'.length > _maxShareDigits)) {
      return;
    }
    setState(() => _calc = next);
    _commit();
  }

  /// The pad's amount as the plan's unit: paise, basis points or shares.
  void _commit() {
    if (_padBad) return;
    final paise = _calc.isEmpty ? 0 : _calc.totalPaise;
    if (_plan.type == SplitType.equal) _leaveEqual();
    final value = switch (_plan.type) {
      SplitType.shares => paise ~/ 100,
      SplitType.adjust => _less ? -paise : paise,
      _ => paise,
    };
    _setInput(_padFor!, value);
  }

  void _switchType(SplitType type) {
    _kept[_plan.type] = (_plan.inputs, _plan.typed);
    final (inputs, typed) = _kept[type] ?? (<String, int>{}, <String>{});
    _plan = _plan.copyWith(type: type, inputs: inputs, typed: typed);
  }

  void _setType(int index) {
    final type = _types[index];
    if (type == _plan.type) return;
    setState(() {
      _switchType(type);
      // Every other way is typed in, so the pad opens with it.
      if (type == SplitType.equal) {
        _padFor = null;
      } else {
        _load(_padFor ?? _ids.first);
      }
    });
    if (_padFor != null) _showPad();
  }

  /// Hands [plan] back, noting who it was chosen over.
  void _finish(SplitPlan plan) =>
      widget.onDone(plan.copyWith(among: _ids.toSet()));

  void _toggleIn(String id) => setState(() {
    final out = {..._plan.out};
    if (!out.remove(id)) out.add(id);
    _plan = _plan.copyWith(out: out);
  });

  /// What a person's row and chip show: the typed unit.
  String _word(AppLocalizations l10n, String id, int? share) {
    final value = _plan.inputs[id] ?? 0;
    return switch (_plan.type) {
      SplitType.equal ||
      SplitType.adjust => share == null ? _rupees(0) : _rupees(share),
      SplitType.exact => _rupees(value),
      SplitType.percent => '${paiseToInput(value)}%',
      SplitType.shares => l10n.splitShareCount(value),
    };
  }

  /// The second line under a name, where the amount box does not say it all.
  String? _sub(AppLocalizations l10n, String id, int? share) =>
      switch (_plan.type) {
        SplitType.equal => null,
        SplitType.exact =>
          _plan.typed.contains(id) ? l10n.splitPadTyped : l10n.splitPadShares,
        SplitType.percent ||
        SplitType.shares => share == null ? null : _rupees(share),
        SplitType.adjust => _signed(_plan.inputs[id] ?? 0),
      };

  String? _signed(int value) => value == 0
      ? null
      : value > 0
      ? '+${_rupees(value)}'
      : '−${_rupees(-value)}';

  Widget _typeTabs(AppLocalizations l10n) => FincySegmented(
    keyPrefix: 'split-how-tab',
    labels: [
      l10n.splitTabEqualShort,
      l10n.splitTabExactShort,
      l10n.splitTabPercentShort,
      l10n.splitTabShares,
      l10n.splitTabAdjustShort,
    ],
    selected: _types.indexOf(_plan.type),
    onChanged: _setType,
  );

  Widget _row(AppLocalizations l10n, SplitHowPerson who, int? share) {
    final inIt = _plan.type != SplitType.equal || !_plan.out.contains(who.id);
    return OrbRow(
      leading: PersonOrb(
        id: who.id,
        name: who.name,
        hue: who.hue,
        size: SplitsTokens.rowOrb,
      ),
      title: who.name,
      subtitle: _sub(l10n, who.id, share),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Semantics(
              label: '${who.name} ${_word(l10n, who.id, share)}',
              child: OutlinedButton(
                key: ValueKey('split-how-amount-${who.id}'),
                onPressed: inIt ? () => _openPad(who.id) : null,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(Space.minTarget, Space.minTarget),
                ),
                child: ExcludeSemantics(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(_word(l10n, who.id, share), maxLines: 1),
                  ),
                ),
              ),
            ),
          ),
          if (_plan.type == SplitType.equal)
            FincyCheck(
              key: ValueKey('split-how-in-${who.id}'),
              value: inIt,
              label: who.name,
              onChanged: (_) => _toggleIn(who.id),
            ),
        ],
      ),
    );
  }

  /// The pad, with everyone in a strip and the chosen person's amount.
  Widget _pad(
    BuildContext context,
    String id,
    List<int>? shares,
    Widget meter,
  ) {
    final l10n = AppLocalizations.of(context);
    final people = widget.people;
    final at = _ids.indexOf(id);
    final next = at < people.length - 1 ? people[at + 1].id : null;
    final typed = _plan.typed.contains(id) && _target != null;
    void close() => setState(() => _padFor = null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _typeTabs(l10n),
        const SizedBox(height: Space.s12),
        SingleChildScrollView(
          key: _padTop,
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (i, p) in people.indexed) ...[
                if (i > 0) const SizedBox(width: Space.s8),
                FincyChip(
                  key: ValueKey('split-pad-person-${p.id}'),
                  label: '${p.name} · ${_word(l10n, p.id, shares?[i])}',
                  single: true,
                  selected: p.id == id,
                  onTap: _padBad ? null : () => setState(() => _load(p.id)),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: Space.s16),
        meter,
        const SizedBox(height: Space.s12),
        Semantics(
          liveRegion: true,
          child:
              !_padBad &&
                  (_plan.type == SplitType.shares ||
                      _plan.type == SplitType.percent)
              ? Text(
                  _word(l10n, id, shares?[at]),
                  key: const ValueKey('split-pad-value'),
                  textAlign: TextAlign.center,
                  style: FincyType.say34,
                )
              : AmountReadout(
                  key: const ValueKey('split-pad-value'),
                  calc: _calc,
                  allowZero: true,
                ),
        ),
        if (_plan.type == SplitType.adjust) ...[
          const SizedBox(height: Space.s8),
          FincySegmented(
            keyPrefix: 'split-pad-sign',
            labels: [l10n.splitPadMore, l10n.splitPadLess],
            selected: _less ? 1 : 0,
            onChanged: (i) {
              setState(() => _less = i == 1);
              _commit();
            },
          ),
        ],
        const SizedBox(height: Space.s16),
        AmountPad(key: ValueKey('split-pad-$id'), onKey: _press),
        const SizedBox(height: Space.s16),
        ButtonPair(
          secondary: FincyButton(
            kind: FincyButtonKind.outline,
            key: ValueKey(typed ? 'split-pad-rest' : 'split-pad-done'),
            label: typed ? l10n.splitPadRest : l10n.splitDone,
            onPressed: typed
                ? () => _free(id)
                : _padBad
                ? null
                : close,
          ),
          primary: FincyButton(
            key: const ValueKey('split-pad-next'),
            label: next == null ? l10n.splitDone : l10n.splitPadNext,
            onPressed: _padBad
                ? null
                : next == null
                ? close
                : () => setState(() => _load(next)),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final people = widget.people;
    final calc =
        widget.compute?.call(_plan) ??
        computeSplit(total: widget.total, ids: _ids, plan: _plan);
    final shares = calc.shares;
    final status = splitStatusText(l10n, calc, _plan.type);
    final other = people.length == 2 ? people[1] : null;
    final meter = _Meter(
      key: const ValueKey('split-how-status'),
      ok: status == null,
      text: status ?? l10n.splitAddsUp(_rupees(widget.total)),
    );
    final pad = _ids.contains(_padFor) ? _padFor : null;
    return PopScope(
      canPop: pad == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => _padFor = null);
      },
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Morph(
          child: KeyedSubtree(
            key: ValueKey(pad != null),
            child: pad != null
                ? _pad(context, pad, shares, meter)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          if (widget.onBack != null)
                            IconButton(
                              key: const ValueKey('split-how-back'),
                              tooltip: MaterialLocalizations.of(
                                context,
                              ).backButtonTooltip,
                              icon: backChevron,
                              onPressed: widget.onBack,
                            ),
                          Expanded(
                            child: Text(
                              l10n.splitHowTitle,
                              style: text.titleLarge,
                            ),
                          ),
                        ],
                      ),
                      if (other != null) ...[
                        const SizedBox(height: Space.s12),
                        SplitQuickCards(
                          other: other,
                          total: widget.total,
                          current: _plan,
                          onPick: _finish,
                        ),
                        const SizedBox(height: Space.s16),
                      ],
                      Morph(
                        child: _more
                            ? _allWays(l10n, shares, meter)
                            : FincyButton(
                                key: const ValueKey('split-how-more'),
                                kind: FincyButtonKind.outline,
                                label: l10n.splitMoreOptions,
                                onPressed: () => setState(() => _more = true),
                              ),
                      ),
                      const SizedBox(height: Space.s16),
                      FincyButton(
                        key: const ValueKey('split-how-done'),
                        label: l10n.splitDone,
                        onPressed: shares != null ? () => _finish(_plan) : null,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  /// Who paid, and every way to divide the amount.
  Widget _allWays(AppLocalizations l10n, List<int>? shares, Widget meter) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final people = widget.people;
    final payer = people.where((p) => p.id == _plan.payerId).firstOrNull;
    return Column(
      key: const ValueKey('split-how-all'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: l10n.splitWhoPaid),
        const SizedBox(height: Space.s8),
        Wrap(
          spacing: Space.s8,
          runSpacing: Space.s8,
          children: [
            for (final p in people)
              FincyChip(
                key: ValueKey('split-how-payer-${p.id}'),
                label: p.name,
                single: true,
                selected: _plan.payerId == p.id,
                onTap: () =>
                    setState(() => _plan = _plan.copyWith(payerId: p.id)),
              ),
          ],
        ),
        MorphSize(
          child: payer == null || payer.onFincy
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: Space.s8),
                  child: Text(
                    l10n.splitPayerNotOnFincy(payer.name),
                    style: text.bodySmall!.copyWith(color: colors.soft),
                  ),
                ),
        ),
        const SizedBox(height: Space.s16),
        _typeTabs(l10n),
        const SizedBox(height: Space.s12),
        FincyCard(
          child: Column(
            children: separated([
              for (var i = 0; i < people.length; i++)
                _row(l10n, people[i], shares?[i]),
            ]),
          ),
        ),
        const SizedBox(height: Space.s8),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              l10n.splitPadHint,
              style: text.bodySmall!.copyWith(color: colors.soft),
            ),
            if (_plan.typed.isNotEmpty)
              TextButton(
                key: const ValueKey('split-pad-clear'),
                onPressed: _clearTyped,
                child: Text(l10n.splitPadClear),
              ),
          ],
        ),
        const SizedBox(height: Space.s12),
        meter,
      ],
    );
  }
}

/// The line above Done: "Adds up to ₹517" with a tick when the split
/// works, or what is left or over in the error colour.
class _Meter extends StatelessWidget {
  const _Meter({super.key, required this.ok, required this.text});

  final bool ok;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final color = ok ? colors.soft : colors.danger;
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (ok) ...[
          Icon(Icons.check_rounded, size: Space.s16, color: color),
          const SizedBox(width: Space.s4),
        ],
        Flexible(
          child: Text(
            text,
            textAlign: TextAlign.end,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium!.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
