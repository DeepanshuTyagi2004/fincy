import 'package:flutter/material.dart';

/// The colours a user can give a category of their own (#111). A category
/// stores the slot, never the colour, so both themes stay readable. Each
/// colour is an icon colour and meets 3:1 on the card surface in its theme
/// (`test/app/category_colours_test.dart`).
abstract final class CategoryPalette {
  static const List<Color> dark = [
    Color(0xFF5CC8B2),
    Color(0xFFF2B866),
    Color(0xFF9AA8FF),
    Color(0xFFFF9F6B),
    Color(0xFFFF6FB5),
    Color(0xFF7CC4F5),
    Color(0xFFB4E06A),
    Color(0xFFC79BFF),
  ];

  static const List<Color> light = [
    Color(0xFF096557),
    Color(0xFF7F5200),
    Color(0xFF4350BC),
    Color(0xFFA8420C),
    Color(0xFFB92A72),
    Color(0xFF0B6BA8),
    Color(0xFF4F6B0A),
    Color(0xFF7C3FC4),
  ];

  /// Number of slots.
  static const int length = 8;

  /// The colour of [slot] in [brightness]; a slot out of range wraps.
  static Color of(Brightness brightness, int slot) {
    final colors = brightness == Brightness.dark ? dark : light;
    return colors[slot % length];
  }
}
