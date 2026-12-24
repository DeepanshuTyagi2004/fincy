import 'package:flutter/material.dart';

/// The colours a user can give a category of their own (#111). A category
/// stores the slot, never the colour, so both themes stay readable. Slot by
/// slot these are the bright and deep tones of `Pigments.custom`.
abstract final class CategoryPalette {
  static const List<Color> dark = [
    Color(0xFFFF9A5C),
    Color(0xFFFFD45E),
    Color(0xFF8FB4FF),
    Color(0xFFFFB02E),
    Color(0xFFFF8FB0),
    Color(0xFF74C0FF),
    Color(0xFFB5D95A),
    Color(0xFFF29BFF),
  ];

  static const List<Color> light = [
    Color(0xFFC92A06),
    Color(0xFF8A5A00),
    Color(0xFF1F3DFF),
    Color(0xFFB84300),
    Color(0xFFC70F49),
    Color(0xFF0B5FB0),
    Color(0xFF3F6B00),
    Color(0xFF8E14BB),
  ];

  /// Number of slots.
  static const int length = 8;

  /// The colour of [slot] in [brightness]; a slot out of range wraps.
  static Color of(Brightness brightness, int slot) {
    final colors = brightness == Brightness.dark ? dark : light;
    return colors[slot % length];
  }
}
