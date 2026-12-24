import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/tokens.dart';

/// A drawing of a notification: a title and a line, dark on a silk card
/// ([onSilk]) and raised on the page.
class SampleToast extends StatelessWidget {
  const SampleToast({
    super.key,
    required this.title,
    required this.body,
    this.onSilk,
  });

  final String title;
  final String body;

  /// The ink of the card under it, which then fills the toast.
  final Color? onSilk;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final fill = onSilk ?? colors.raised;
    final ink = onSilk == null ? colors.text : Pigments.onDeep;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(Space.s12),
      margin: const EdgeInsets.only(top: Space.s8),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(Radii.tile),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: FincyType.s.copyWith(
              color: ink,
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(body, style: FincyType.s.copyWith(color: ink)),
        ],
      ),
    );
  }
}
