import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/format.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/section_header.dart';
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

  /// Only people on Fincy can be the payer.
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

String _rupees(int paise) =>
    formatRupees(Paise(paise.abs()), paise: paise.abs() % 100 != 0);

/// Why a plan cannot be saved yet, in the unit of its type ("₹100 left",
/// "20% over"); null when the shares add up. Shared by the How step, the
/// popup's pinned line and the page's footer.
String? splitStatusText(AppLocalizations l10n, SplitCalc calc, SplitType type) {
  if (calc.shares != null) return null;
  if (calc.negative) return l10n.splitBelowZero;
  return switch (calc.unit) {
    SplitUnit.none => l10n.splitNeedShare,
    SplitUnit.paise when type == SplitType.equal => l10n.splitNeedShare,
    SplitUnit.paise =>
      calc.left > 0
          ? l10n.splitLeftPaise(_rupees(calc.left))
          : l10n.splitOverPaise(_rupees(calc.left)),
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
/// shares or adjustments, with four quick cards first for a split of two.
/// Pure UI over its props; [onDone] returns the plan. It reads [plan] and
/// [people] once: the host remounts it with a new key when they change.
/// [total] is read on every build.
class SplitHow extends StatefulWidget {
  const SplitHow({
    super.key,
    required this.total,
    required this.people,
    required this.plan,
    required this.onDone,
    required this.onBack,
  });

  /// Paise to split.
  final int total;
  final List<SplitHowPerson> people;
  final SplitPlan plan;
  final ValueChanged<SplitPlan> onDone;
  final VoidCallback onBack;

  @override
  State<SplitHow> createState() => _SplitHowState();
}

const _types = SplitType.values;

const _fieldWidth = 96.0;

/// A share weight has at most this many digits, so `total * weight` cannot
/// overflow when the split is apportioned.
const _maxShareDigits = 6;

class _SplitHowState extends State<SplitHow> {
  late SplitPlan _plan = widget.plan;
  final _controllers = <String, TextEditingController>{};

  /// Inputs of the tabs left behind, so coming back restores them.
  late final _kept = <SplitType, Map<String, int>>{};

  /// Rows whose amount stays put when the others rebalance (exact and
  /// percent only): ones the user locked and every row they typed in. A tap
  /// on the lock frees a row. Cleared when the tab changes.
  final _locked = <String>{};

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> get _ids => [for (final p in widget.people) p.id];

  TextEditingController _controller(String id) =>
      _controllers['${_plan.type.name}:$id'] ??= TextEditingController(
        text: _show(_plan.inputs[id]),
      );

  String _show(int? value) {
    if (value == null || value == 0) return '';
    return switch (_plan.type) {
      SplitType.shares => '$value',
      SplitType.adjust =>
        value < 0 ? '-${paiseToInput(-value)}' : paiseToInput(value),
      _ => paiseToInput(value),
    };
  }

  /// The typed text as the plan's unit. Anything that is not a number counts
  /// as 0; only adjust takes a minus sign.
  int _parse(String raw) {
    var text = raw.trim();
    if (text.endsWith('.')) text = text.substring(0, text.length - 1);
    switch (_plan.type) {
      case SplitType.shares:
        return RegExp('^\\d{1,$_maxShareDigits}\$').hasMatch(text)
            ? int.parse(text)
            : 0;
      case SplitType.percent:
        final match = RegExp(r'^(\d{1,9})(?:\.(\d{1,2}))?$').firstMatch(text);
        if (match == null) return 0;
        final fraction = (match.group(2) ?? '').padRight(2, '0');
        return int.parse(match.group(1)!) * 100 + int.parse(fraction);
      case SplitType.adjust:
        final negative = text.startsWith('-');
        final paise = parsePaise(negative ? text.substring(1) : text) ?? 0;
        return negative ? -paise : paise;
      case SplitType.equal:
      case SplitType.exact:
        return parsePaise(text) ?? 0;
    }
  }

  /// What exact and percent inputs add up to (paise or basis points); null
  /// for the tabs that have no target and so no lock.
  int? get _target => switch (_plan.type) {
    SplitType.exact => widget.total,
    SplitType.percent => 10000,
    _ => null,
  };

  void _setInput(String id, String text) => setState(() {
    final inputs = {..._plan.inputs, id: _parse(text)};
    _locked.add(id);
    _rebalance(inputs);
    _plan = _plan.copyWith(inputs: inputs);
  });

  /// Hands what the locked rows leave of the target to the rest,
  /// in proportion to what they hold now (equally when
  /// they hold nothing). Over the target they all drop to 0, so the meter
  /// shows the excess. Writes [inputs] and the rows' fields.
  void _rebalance(Map<String, int> inputs) {
    final target = _target;
    final free = [
      for (final id in _ids)
        if (!_locked.contains(id)) id,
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
      _controller(free[i]).text = _show(parts[i]);
    }
  }

  void _toggleLock(String id) => setState(() {
    if (!_locked.remove(id)) _locked.add(id);
  });

  void _setType(int index) {
    if (_types[index] == _plan.type) return;
    _kept[_plan.type] = _plan.inputs;
    _locked.clear();
    setState(
      () => _plan = _plan.copyWith(
        type: _types[index],
        inputs: _kept[_types[index]] ?? {},
      ),
    );
  }

  void _toggleIn(String id) => setState(() {
    final out = {..._plan.out};
    if (!out.remove(id)) out.add(id);
    _plan = _plan.copyWith(out: out);
  });

  FilteringTextInputFormatter get _formatter =>
      FilteringTextInputFormatter.allow(switch (_plan.type) {
        SplitType.shares => RegExp('^\\d{0,$_maxShareDigits}'),
        SplitType.adjust => RegExp(r'^-?\d*\.?\d{0,2}'),
        _ => RegExp(r'^\d*\.?\d{0,2}'),
      });

  Widget _trailing(
    AppLocalizations l10n,
    SplitHowPerson who,
    int index,
    List<int>? shares,
  ) {
    if (_plan.type == SplitType.equal) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (shares != null && shares[index] > 0)
            Flexible(
              child: AmountText(
                Paise(shares[index]),
                paise: shares[index] % 100 != 0,
              ),
            ),
          Semantics(
            label: who.name,
            child: Checkbox(
              key: ValueKey('split-how-in-${who.id}'),
              value: !_plan.out.contains(who.id),
              onChanged: (_) => _toggleIn(who.id),
            ),
          ),
        ],
      );
    }
    final type = _plan.type;
    final field = Semantics(
      label: who.name,
      child: TextField(
        key: ValueKey('split-how-field-${who.id}'),
        controller: _controller(who.id),
        keyboardType: TextInputType.numberWithOptions(
          decimal: type != SplitType.shares,
          signed: type == SplitType.adjust,
        ),
        inputFormatters: [_formatter],
        textAlign: TextAlign.end,
        onChanged: (text) => _setInput(who.id, text),
        decoration: InputDecoration(
          prefixText: type == SplitType.percent || type == SplitType.shares
              ? null
              : '₹ ',
          suffixText: type == SplitType.percent ? '%' : null,
        ),
      ),
    );
    if (_target == null) return field;
    final locked = _locked.contains(who.id);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _fieldWidth),
            child: field,
          ),
        ),
        IconButton(
          key: ValueKey('split-how-lock-${who.id}'),
          tooltip: locked
              ? l10n.splitUnlockRow(who.name)
              : l10n.splitLockRow(who.name),
          isSelected: locked,
          icon: const Icon(Icons.lock_open_rounded),
          selectedIcon: const Icon(Icons.lock_rounded),
          onPressed: () => _toggleLock(who.id),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final people = widget.people;
    final calc = computeSplit(total: widget.total, ids: _ids, plan: _plan);
    final shares = calc.shares;
    final status = splitStatusText(l10n, calc, _plan.type);
    final payerBlocked =
        _plan.payerId != 'me' &&
        shares != null &&
        [
          for (var i = 0; i < people.length; i++)
            if (!people[i].onFincy && shares[i] > 0) i,
        ].isNotEmpty;
    final canDone = shares != null && !payerBlocked;
    final other = people.length == 2 ? people[1] : null;

    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                key: const ValueKey('split-how-back'),
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: widget.onBack,
              ),
              Expanded(
                child: Text(
                  l10n.splitHowTitle,
                  style: text.titleLarge,
                  semanticsLabel: l10n.splitHowTitle,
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
              onPick: widget.onDone,
            ),
            const SizedBox(height: Space.s16),
            SplitMoreWays(label: l10n.splitMoreWays),
          ],
          const SizedBox(height: Space.s12),
          SectionHeader(title: l10n.splitWhoPaid),
          const SizedBox(height: Space.s8),
          Wrap(
            spacing: Space.s24,
            runSpacing: Space.s8,
            children: [
              for (final p in people)
                if (p.onFincy)
                  _PayerOrb(
                    key: ValueKey('split-how-payer-${p.id}'),
                    person: p,
                    selected: _plan.payerId == p.id,
                    onTap: () =>
                        setState(() => _plan = _plan.copyWith(payerId: p.id)),
                  ),
            ],
          ),
          if (payerBlocked) ...[
            const SizedBox(height: Space.s8),
            Text(
              l10n.splitPayerNotOnFincy,
              style: text.bodySmall!.copyWith(color: colors.error),
            ),
          ],
          const SizedBox(height: Space.s16),
          _ModeTabs(
            labels: [
              l10n.splitTabEqualShort,
              l10n.splitTabExactShort,
              l10n.splitTabPercentShort,
              l10n.splitTabShares,
              l10n.splitTabAdjustShort,
            ],
            selected: _types.indexOf(_plan.type),
            onChanged: _setType,
          ),
          const SizedBox(height: Space.s12),
          FincyCard(
            child: Column(
              children: separated([
                for (var i = 0; i < people.length; i++)
                  OrbRow(
                    leading: PersonOrb(
                      id: people[i].id,
                      hue: people[i].hue,
                      size: SplitsTokens.rowOrb,
                    ),
                    title: people[i].name,
                    trailing: _trailing(l10n, people[i], i, shares),
                  ),
              ]),
            ),
          ),
          const SizedBox(height: Space.s12),
          _Meter(
            key: const ValueKey('split-how-status'),
            ok: status == null,
            text: status ?? l10n.splitAddsUp(_exact(widget.total)),
          ),
          const SizedBox(height: Space.s16),
          FincyButton(
            kind: FincyButtonKind.outline,
            key: const ValueKey('split-how-done'),
            label: l10n.splitDone,
            onPressed: canDone ? () => widget.onDone(_plan) : null,
          ),
        ],
      ),
    );
  }
}

String _exact(int paise) => formatRupees(Paise(paise), paise: true);

/// A payer choice: the person's orb with their name under it. The chosen one
/// has an accent ring and name.
class _PayerOrb extends StatelessWidget {
  const _PayerOrb({
    super.key,
    required this.person,
    required this.selected,
    required this.onTap,
  });

  final SplitHowPerson person;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: selected,
      excludeSemantics: true,
      label: person.name,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Radii.card),
        child: SizedBox(
          width: _payerWidth,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.s4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected
                          ? colors.accent
                          : colors.accent.withValues(alpha: 0),
                      width: SplitsTokens.selectStroke,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(Space.s4),
                    child: Opacity(
                      opacity: selected ? 1 : .75,
                      child: PersonOrb(
                        id: person.id,
                        hue: person.hue,
                        size: _payerOrb,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: Space.s4),
                Text(
                  person.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.labelLarge!.copyWith(
                    color: selected ? colors.accent : colors.text2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

const _payerWidth = 72.0;
const _payerOrb = 56.0;

/// The five ways to split as plain text tabs, the chosen one underlined in
/// the accent colour. Each is keyed `split-how-tab-<index>`.
class _ModeTabs extends StatelessWidget {
  const _ModeTabs({
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme.labelLarge!;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.line)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == selected,
                excludeSemantics: true,
                label: labels[i],
                child: InkWell(
                  key: ValueKey('split-how-tab-$i'),
                  onTap: () => onChanged(i),
                  child: Container(
                    height: Space.minTarget,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: i == selected
                              ? colors.accent
                              : colors.accent.withValues(alpha: 0),
                          width: SplitsTokens.selectStroke,
                        ),
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: Space.s4),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        labels[i],
                        maxLines: 1,
                        style: text.copyWith(
                          color: i == selected ? colors.accent : colors.text2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The line above Done: "Adds up to ₹517.00" with a tick when the split
/// works, or what is left or over in the error colour.
class _Meter extends StatelessWidget {
  const _Meter({super.key, required this.ok, required this.text});

  final bool ok;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final color = ok ? colors.accent : colors.error;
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
