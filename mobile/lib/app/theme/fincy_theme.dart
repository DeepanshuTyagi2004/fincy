import 'package:flutter/material.dart';

import '../page_morph.dart';
import 'control_themes.dart';
import 'fincy_colors.dart';
import 'fincy_type.dart';
import 'tokens.dart';

/// The two Fincy themes, built from the same tokens (UI_RULES.md §2).
abstract final class FincyTheme {
  static ThemeData dark() => _build(Brightness.dark, FincyColors.dark);

  static ThemeData light() => _build(Brightness.light, FincyColors.light);

  static ThemeData _build(Brightness brightness, FincyColors c) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: c.accent,
      onPrimary: c.onAccent,
      secondary: c.surface3,
      onSecondary: c.text,
      error: c.error,
      onError: c.bg,
      surface: c.surface,
      onSurface: c.text,
      onSurfaceVariant: c.text2,
      outline: c.text3,
      outlineVariant: c.line,
      surfaceContainerLowest: c.bg,
      surfaceContainerLow: c.surface,
      surfaceContainer: c.surface2,
      surfaceContainerHigh: c.surface3,
      surfaceContainerHighest: c.surface3,
    );
    final base = FincyType.textTheme().apply(
      bodyColor: c.text,
      displayColor: c.text,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: c.bg,
      canvasColor: c.bg,
      fontFamily: FincyType.family,
      textTheme: base,
      extensions: [c],
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PageMorph(),
          TargetPlatform.iOS: PageMorph(swipeBack: true),
        },
      ),
      dividerColor: c.line,
      inputDecorationTheme: ControlThemes.field(c),
      switchTheme: ControlThemes.toggle(c),
      checkboxTheme: ControlThemes.check(c),
      chipTheme: ControlThemes.chip(c),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.card),
        ),
      ),
    );
  }
}
