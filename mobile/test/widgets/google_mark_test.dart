import 'package:fincy/widgets/google_mark.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the mark never needs repainting', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: GoogleMark(),
      ),
    );
    final painter = tester
        .widget<CustomPaint>(
          find.descendant(
            of: find.byType(GoogleMark),
            matching: find.byType(CustomPaint),
          ),
        )
        .painter!;
    expect(painter.shouldRepaint(painter), isFalse);
  });
}
