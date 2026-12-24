/// Sizes and motion of the number and graph parts (docs/design/mono,
/// `parts-css.js`, `more.js`, `wave.js`, `dates.js`).
library;

import 'package:flutter/animation.dart';

/// The number pad with the calculator key (`c-keypad` option 5).
abstract final class KeypadTokens {
  /// A digit key. Five of the sign keys must still be 48 dp high.
  static const double keyHeight = 62;
  static const double gap = 4;
  static const int rows = 4;
  static const double radius = 16;

  /// The whole pad.
  static const double height = rows * keyHeight + (rows - 1) * gap;

  /// The calculator key and the sign column, shut and open.
  static const double sideShut = 48;
  static const double sideOpen = 84;
  static const Duration morph = Duration(milliseconds: 420);
  static const Cubic curve = Cubic(.3, .9, .25, 1);

  /// Each sign key starts this share of [morph] after the one below it.
  static const double stagger = 35 / 420;

  /// Where a sign key comes from: lower, taller and blurred.
  static const double signDrop = .6;
  static const double signStretch = 1.5;
  static const double signBlur = 6;
}

/// The one date picker (`dates.js`).
abstract final class DatePickerTokens {
  static const int firstYear = 2000;

  /// How far ahead a picker that allows future days goes.
  static const int futureYears = 10;
  static const int weeks = 6;
  static const int monthColumns = 3;
  static const double monthHeight = 56;
  static const double dayRadius = 12;
}

/// A number whose digits roll like a counter.
abstract final class RollingTokens {
  static const Duration roll = Duration(milliseconds: 700);
  static const Cubic curve = Cubic(.2, .8, .2, 1);
}

/// The thread meter.
abstract final class MeterTokens {
  static const double height = 3;

  /// Compare's bars, and the widths of the month before and amount after one.
  static const double bar = 12;
  static const double barLabel = 48;
  static const double barAmount = 80;
}

/// Silk columns (`c-bars` option 5).
abstract final class ColumnTokens {
  static const double height = 160;
  static const double gap = 8;
  static const double topRadius = 14;
  static const double footRadius = 4;
  static const double minBar = 8;

  /// Pale fill of a column that is not chosen.
  static const double paleShare = .2;
}

/// The month grid (`c-month` option 1).
abstract final class MonthGridTokens {
  static const double cellHeight = 60;
  static const double gap = 4;
  static const double cellRadius = 10;
  static const double selectedBorder = 1.5;
  static const double barHeight = 3;
  static const double barMin = 8;
  static const double barSpan = 28;
}

/// The wave of the month (`wave.js`).
abstract final class WaveTokens {
  static const double height = 132;

  /// A day number sits centred on its place.
  static const Offset labelShift = Offset(-.5, 0);
  static const double line = 2;
  static const double tick = 1;

  /// Half height of the quiet ticks on empty days, and ticks per day.
  static const double rest = 2.5;
  static const int ticksPerDay = 3;

  /// Line length: `floor + span * (paise / biggest) ^ power`.
  static const double floor = .05;
  static const double span = .95;
  static const double power = .45;

  /// Room kept above and below the longest line.
  static const double margin = 3;

  /// With a day picked: other lines this faint, and lines near it lifted.
  static const double dimmed = .26;
  static const double restLift = .86;
  static const double nearLift = .14;
  static const double nearDays = 2.5;
  static const Duration pick = Duration(milliseconds: 220);
  static const Duration entrance = Duration(milliseconds: 900);

  /// Share of the entrance each line takes to grow.
  static const double grow = .2;
}

/// The draggable line chart (`ui.curve`).
abstract final class CurveTokens {
  static const double height = 180;
  static const double line = 2;
  static const double areaAlpha = .3;

  /// Room above the plot for the label of the picked point.
  static const double tipRoom = 48;
  static const double tickRow = 26;
  static const double markWidth = 4;
  static const double markHeight = 20;
  static const double stopDash = 1.5;
  static const double stopGap = 3;
  static const double limitDash = 4;
  static const double baseline = 1;

  /// Bezier handles reach this share of the way to the next point.
  static const double handle = 1 / 3;

  /// Head room over the highest point.
  static const double headroom = 1.06;
}

/// The share arc of the insights glimpse card.
abstract final class ArcTokens {
  static const double width = 140;
  static const double height = 76;
  static const double radius = 61;
  static const double stroke = 13;

  /// Gap between segments as a share of the whole arc.
  static const double gap = .014;
  static const double baseline = 6;
}

/// The card that asks, and its stack.
abstract final class AskingTokens {
  static const double height = 264;

  /// The stack grows with large text up to this factor, then the card scrolls.
  static const double maxGrowth = 1.5;
  static const double buttonHeight = 48;
  static const int buttonLines = 1;

  /// The rupee sign and the paise, as shares of the amount's size.
  static const double rupeeShare = .72;
  static const double paiseShare = .46;
}
