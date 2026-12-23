import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';

import '../app/format.dart';
import '../app/money_input.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_type.dart';
import '../app/theme/tokens.dart';
import '../l10n/gen/app_localizations.dart';
import 'amount_calc.dart';
import 'amount_pad.dart';
import 'fincy_bottom_sheet.dart';
import 'fincy_button.dart';

/// The sum line, the live total and why it cannot be used. For an amount page
/// that shows an [AmountPad] inline, and inside the calculator sheet.
///
/// `AmountReadout(calc: calc)`
class AmountReadout extends StatelessWidget {
  const AmountReadout({super.key, required this.calc, this.allowZero = false});

  final AmountCalc calc;

  /// Zero is a value here (a share of a split), so nothing is said about it.
  final bool allowZero;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final error =
        calc.isEmpty ||
            (allowZero &&
                calc.error == AmountError.notPositive &&
                calc.totalPaise == 0)
        ? null
        : switch (calc.error) {
            AmountError.divideByZero => l10n.calcDivideByZero,
            AmountError.notPositive => l10n.calcNotPositive,
            AmountError.aboveMax => l10n.calcAboveMax(
              formatRupees(
                Paise(calc.maxPaise),
                paise: calc.maxPaise % 100 != 0,
              ),
            ),
            null => null,
          };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Scrolls from the end, so the newest key is always in view.
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          reverse: true,
          child: Text(
            calc.sumText,
            key: const ValueKey('amount-sum'),
            style: FincyType.p.copyWith(color: colors.soft),
          ),
        ),
        const SizedBox(height: Space.s8),
        Semantics(
          liveRegion: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              calc.totalText,
              key: const ValueKey('amount-total'),
              maxLines: 1,
              style: FincyType.n60.copyWith(color: colors.text),
            ),
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: Space.s8),
          Semantics(
            liveRegion: true,
            child: Text(
              error,
              textAlign: TextAlign.center,
              style: FincyType.s.copyWith(color: colors.danger),
            ),
          ),
        ],
      ],
    );
  }
}

/// The calculator in a bottom sheet, for amount fields inside forms. Returns
/// paise, or null when the sheet is closed.
///
/// `final paise = await showAmountCalculator(context, initialPaise: 1200);`
Future<int?> showAmountCalculator(
  BuildContext context, {
  int initialPaise = 0,
  int maxPaise = maxAmountPaise,
}) => showFincyBottomSheet<int>(
  context,
  title: AppLocalizations.of(context).calcTitle,
  builder: (sheet) => _CalculatorBody(
    initialPaise: initialPaise,
    maxPaise: maxPaise,
    onDone: (paise) => Navigator.of(sheet).pop(paise),
  ),
);

class _CalculatorBody extends StatefulWidget {
  const _CalculatorBody({
    required this.initialPaise,
    required this.maxPaise,
    required this.onDone,
  });

  final int initialPaise;
  final int maxPaise;
  final ValueChanged<int> onDone;

  @override
  State<_CalculatorBody> createState() => _CalculatorBodyState();
}

class _CalculatorBodyState extends State<_CalculatorBody> {
  late AmountCalc _calc = AmountCalc(
    initialPaise: widget.initialPaise,
    maxPaise: widget.maxPaise,
  );

  @override
  Widget build(BuildContext context) {
    final paise = _calc.paise;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AmountReadout(calc: _calc),
        const SizedBox(height: Space.s16),
        AmountPad(
          initiallyOpen: true,
          onKey: (key) => setState(() => _calc = _calc.press(key)),
        ),
        const SizedBox(height: Space.s16),
        FincyButton(
          key: const ValueKey('amount-done'),
          label: AppLocalizations.of(context).calcDone,
          onPressed: paise == null ? null : () => widget.onDone(paise),
        ),
      ],
    );
  }
}

/// The calculator button beside an amount field. It fills [controller] as if
/// the amount had been typed, so the field's validation still applies.
///
/// `AmountCalculatorButton(controller: amount, onChanged: (_) => setState((){}))`
class AmountCalculatorButton extends StatelessWidget {
  const AmountCalculatorButton({
    super.key,
    required this.controller,
    this.maxPaise = maxAmountPaise,
    this.onChanged,
  });

  final TextEditingController controller;
  final int maxPaise;

  /// What the field's own `onChanged` would get: setting a controller does not
  /// call it.
  final ValueChanged<String>? onChanged;

  Future<void> _open(BuildContext context) async {
    final paise = await showAmountCalculator(
      context,
      initialPaise: parsePaise(controller.text.replaceAll(',', '')) ?? 0,
      maxPaise: maxPaise,
    );
    if (paise == null) return;
    final text = paiseToInput(paise);
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    onChanged?.call(text);
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: AppLocalizations.of(context).calcTitle,
    icon: const Icon(Icons.calculate_outlined),
    onPressed: () => _open(context),
  );
}
