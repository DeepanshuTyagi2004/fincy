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

/// An amount in a form. A tap, or the first look at it while it is empty (or
/// [autofocus] is set), opens Fincy's own number pad in a sheet; the phone's
/// keyboard never shows.
///
/// `AmountField(controller: amount, label: l10n.splitsAmountLabel, onChanged: (_) => setState((){}))`
class AmountField extends StatefulWidget {
  const AmountField({
    super.key,
    required this.controller,
    required this.label,
    this.maxPaise = maxAmountPaise,
    this.onChanged,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String label;

  /// Opens the pad at once although there is an amount: it is being changed.
  final bool autofocus;
  final int maxPaise;

  /// Called with the new text: setting a controller calls nothing itself.
  final ValueChanged<String>? onChanged;

  @override
  State<AmountField> createState() => _AmountFieldState();
}

class _AmountFieldState extends State<AmountField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    if (widget.autofocus || widget.controller.text.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _open();
      });
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    _focus.requestFocus();
    final paise = await showAmountCalculator(
      context,
      initialPaise: parsePaise(widget.controller.text.replaceAll(',', '')) ?? 0,
      maxPaise: widget.maxPaise,
    );
    if (paise == null) return;
    final text = paiseToInput(paise);
    widget.controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    widget.onChanged?.call(text);
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: widget.controller,
    focusNode: _focus,
    // Read only, so no keyboard of the phone's.
    readOnly: true,
    showCursor: false,
    enableInteractiveSelection: false,
    onTap: _open,
    decoration: InputDecoration(
      labelText: widget.label,
      prefixText: '₹ ',
      suffixIcon: const Icon(Icons.dialpad_rounded),
    ),
  );
}
