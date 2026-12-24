import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/features/splits/person_grid.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_fincy.dart';

void main() {
  for (final dark in [true, false]) {
    testWidgets('a picked face stands out, dark: $dark', (tester) async {
      await pumpFincy(
        tester,
        const PersonGridTile(id: 'r', name: 'Rohan', selected: true),
        dark: dark,
      );
      final face = tester.widget<DecoratedBox>(
        find
            .ancestor(of: find.text('R'), matching: find.byType(DecoratedBox))
            .first,
      );
      final colors = tester.element(find.text('R')).fincyColors;
      final fill = (face.decoration as BoxDecoration).color!;
      final letter = tester.widget<Text>(find.text('R')).style!.color!;
      double contrast(Color a, Color b) {
        final (x, y) = (a.computeLuminance() + .05, b.computeLuminance() + .05);
        return x > y ? x / y : y / x;
      }

      expect(contrast(fill, letter), greaterThan(4.5));
      expect(contrast(fill, colors.surface), greaterThan(3));
    });
  }
}
