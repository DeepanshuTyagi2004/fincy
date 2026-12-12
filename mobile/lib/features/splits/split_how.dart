import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/foundation.dart' show mapEquals;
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
import '../../widgets/fincy_segmented.dart';
import '../../widgets/section_header.dart';
import 'split_math.dart';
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
  return l10n.splitEachLine(
    parts.length,
    _rupees(parts.reduce((a, b) => a < b ? a : b)),
  );
}

/// Who paid and how it is split: equally, by exact amounts, percentages,
/// shares or adjustments, with four quick choices first for a split of two. Pure UI over its props; [onDone] returns the plan. It reads [plan]
/// and [people] once: the host remounts it with a new key when they change.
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

/// A share weight has at most this many digits, so `total * weight` cannot
/// overflow when the split is apportioned.
const _maxShareDigits = 6;

class _SplitHowState extends State<SplitHow> {
  late SplitPlan _plan = widget.plan;
  final _controllers = <String, TextEditingController>{};

  /// Inputs of the tabs left behind, so coming back restores them.
  late final _kept = <SplitType, Map<String, int>>{};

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

  void _setInput(String id, String text) => setState(() {
    final inputs = {..._plan.inputs, id: _parse(text)};
    _plan = _plan.copyWith(inputs: inputs);
  });

  void _setType(int index) {
    if (_types[index] == _plan.type) return;
    _kept[_plan.type] = _plan.inputs;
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
    return Semantics(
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
            _QuickChoices(
              other: other,
              total: widget.total,
              current: _plan,
              onPick: widget.onDone,
            ),
            const SizedBox(height: Space.s16),
            _MoreWays(label: l10n.splitMoreWays),
          ],
          const SizedBox(height: Space.s12),
          SectionHeader(title: l10n.splitPaidBy),
          const SizedBox(height: Space.s8),
          Wrap(
            spacing: Space.s8,
            runSpacing: Space.s8,
            children: [
              for (final p in people)
                if (p.onFincy)
                  ChoiceChip(
                    key: ValueKey('split-how-payer-${p.id}'),
                    avatar: PersonOrb(
                      id: p.id,
                      hue: p.hue,
                      size: SplitsTokens.chipOrb,
                    ),
                    label: Text(p.name),
                    selected: _plan.payerId == p.id,
                    onSelected: (_) =>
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
          FincySegmented(
            keyPrefix: 'split-how-tab',
            labels: ['=', '₹', '%', l10n.splitTabShares, '±'],
            semanticLabels: [
              l10n.splitTabEqually,
              l10n.splitTabExact,
              l10n.splitTabPercent,
              l10n.splitTabShares,
              l10n.splitTabAdjust,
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
          if (status != null) ...[
            const SizedBox(height: Space.s8),
            Text(
              status,
              key: const ValueKey('split-how-status'),
              style: text.bodyMedium!.copyWith(color: colors.error),
              textAlign: TextAlign.end,
            ),
          ],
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

/// The four plans most two-person splits are: who paid, and equally or owed
/// everything. One tap hands the plan back and the host returns to the form.
class _QuickChoices extends StatelessWidget {
  const _QuickChoices({
    required this.other,
    required this.total,
    required this.current,
    required this.onPick,
  });

  final SplitHowPerson other;
  final int total;
  final SplitPlan current;
  final ValueChanged<SplitPlan> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final choices = <(String, String, SplitPlan)>[
      ('you-paid', l10n.splitQuickYouPaid, const SplitPlan()),
      (
        'you-owed',
        l10n.splitQuickYouOwed,
        SplitPlan(
          type: SplitType.exact,
          inputs: {'me': 0, other.id: total},
          owedBy: other.id,
        ),
      ),
      // Only a person on Fincy can be the payer.
      if (other.onFincy) ...[
        (
          'they-paid',
          l10n.splitQuickTheyPaid(other.name),
          SplitPlan(payerId: other.id),
        ),
        (
          'they-owed',
          l10n.splitQuickTheyOwed(other.name),
          SplitPlan(
            type: SplitType.exact,
            payerId: other.id,
            inputs: {'me': total, other.id: 0},
            owedBy: 'me',
          ),
        ),
      ],
    ];
    return Wrap(
      spacing: Space.s8,
      runSpacing: Space.s8,
      children: [
        for (final (key, label, plan) in choices)
          ChoiceChip(
            key: ValueKey('split-how-quick-$key'),
            label: Text(label),
            selected: _same(plan, current),
            onSelected: (_) => onPick(plan),
          ),
      ],
    );
  }

  static bool _same(SplitPlan a, SplitPlan b) =>
      a.type == b.type &&
      a.payerId == b.payerId &&
      a.owedBy == b.owedBy &&
      a.out.isEmpty == b.out.isEmpty &&
      mapEquals(a.inputs, b.inputs);
}

/// "More ways": the line between the quick choices and the full step.
class _MoreWays extends StatelessWidget {
  const _MoreWays({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Row(
      children: [
        Expanded(child: Divider(color: colors.surface3)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.s12),
          child: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodySmall!.copyWith(color: colors.text2),
          ),
        ),
        Expanded(child: Divider(color: colors.surface3)),
      ],
    );
  }
}
