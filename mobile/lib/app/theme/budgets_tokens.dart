/// Budgets tab (prototype `dmArc()` and `dmRow()`): the half-ring gauge, the
/// dot rows under each category and the sizes around them.
abstract final class BudgetGaugeTokens {
  /// The design's gauge box; it scales down to fit narrower cards.
  static const double width = 300;
  static const double height = 164;

  /// Baseline of the arcs inside the box and the arcs' radii, outer first.
  static const double baseline = 158;
  static const List<double> radii = [128, 111, 94, 77];

  /// Centre-to-centre dot spacing along an arc, and the dot radius.
  static const double pitch = 13;
  static const double dotRadius = 3.6;

  /// Inner diameter of the innermost arc, where the number sits.
  static const double innerWidth = 154;

  /// Dots in the row under a category, and their radius there.
  static const int rowDots = 24;
  static const double rowDotRadius = 3;

  /// Space between a category's text line and its dot row.
  static const double rowGap = 12;
}
