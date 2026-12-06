import 'package:flutter/material.dart';

import 'dot_matrix.dart';

/// Digits drawn as dots in the 5x7 font (prototype `dotDigits()`). The
/// semantics label is the text itself.
class DotDigits extends StatelessWidget {
  const DotDigits(this.text, {super.key, this.on, this.delay = Duration.zero});

  final String text;
  final Color? on;
  final Duration delay;

  @override
  Widget build(BuildContext context) =>
      DotMatrix.digits(text, on: on, delay: delay);
}
