import 'package:flutter/material.dart';

import 'control_tokens.dart';
import 'fincy_colors.dart';
import 'fincy_type.dart';
import 'tokens.dart';

/// Material's own fields, switches, ticks and chips in the Mono look, for the
/// screens that use them directly. State colours use `fromMap`, which compares
/// equal from one build to the next: a `resolveWith` closure never does, and
/// the app would animate the theme on every rebuild.
abstract final class ControlThemes {
  /// The line field: a label above the text and one rule under it.
  static InputDecorationThemeData field(FincyColors c) {
    UnderlineInputBorder rule(Color color) => UnderlineInputBorder(
      borderSide: BorderSide(color: color, width: ControlTokens.stroke),
    );
    final label = FincyType.body.copyWith(color: c.soft);
    return InputDecorationThemeData(
      floatingLabelBehavior: FloatingLabelBehavior.always,
      contentPadding: const EdgeInsets.symmetric(vertical: Space.s8),
      labelStyle: label,
      // A floating label is drawn at 3/4 size.
      floatingLabelStyle: label,
      hintStyle: FincyType.body.copyWith(color: c.soft),
      helperStyle: FincyType.s.copyWith(color: c.soft),
      counterStyle: FincyType.s.copyWith(color: c.soft),
      errorStyle: FincyType.s.copyWith(color: c.danger),
      errorMaxLines: 3,
      enabledBorder: rule(c.faint),
      disabledBorder: rule(c.line),
      focusedBorder: rule(c.text),
      errorBorder: rule(c.danger),
      focusedErrorBorder: rule(c.danger),
      border: rule(c.faint),
    );
  }

  static SwitchThemeData toggle(FincyColors c) => SwitchThemeData(
    thumbColor: WidgetStatePropertyAll(c.page),
    trackColor: WidgetStateProperty<Color>.fromMap({
      WidgetState.selected: c.text,
      WidgetState.any: c.faint,
    }),
    trackOutlineColor: WidgetStatePropertyAll(c.page.withValues(alpha: 0)),
  );

  /// Tick only: no box once ticked, a quiet outline until then.
  static CheckboxThemeData check(FincyColors c) => CheckboxThemeData(
    fillColor: WidgetStatePropertyAll(c.page.withValues(alpha: 0)),
    checkColor: WidgetStatePropertyAll(c.text),
    side: WidgetStateBorderSide.fromMap({
      WidgetState.selected: BorderSide.none,
      WidgetState.any: BorderSide(color: c.soft, width: ControlTokens.stroke),
    }),
  );

  /// The tint chip.
  static ChipThemeData chip(FincyColors c) => ChipThemeData(
    color: WidgetStateProperty<Color>.fromMap({
      WidgetState.selected: c.text,
      WidgetState.any: Color.lerp(c.page, c.text, ControlTokens.chipTint)!,
    }),
    labelStyle: FincyType.p.copyWith(
      fontWeight: FontWeight.w500,
      color: _SelectedInk(selected: c.page, other: c.text),
    ),
    side: BorderSide.none,
    showCheckmark: false,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Radii.control),
    ),
  );
}

/// A chip label's colour. A real [Color] (the theme blends it), and equal from
/// one build to the next.
class _SelectedInk extends WidgetStateColor {
  _SelectedInk({required this.selected, required this.other})
    : super(other.toARGB32());

  final Color selected;
  final Color other;

  @override
  Color resolve(Set<WidgetState> states) =>
      states.contains(WidgetState.selected) ? selected : other;

  @override
  bool operator ==(Object other) =>
      other is _SelectedInk &&
      other.selected == selected &&
      other.other == this.other;

  @override
  int get hashCode => Object.hash(selected, other);
}
