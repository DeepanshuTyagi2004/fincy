import 'package:fincy/app/format.dart';
import 'package:fincy/app/mask_amounts.dart';
import 'package:fincy/features/home/hero_card.dart';
import 'package:fincy/widgets/fincy_tabs.dart';
import 'package:fincy/widgets/rolling_number.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The amount on Home's big number. Its digits roll one per `Text`, so it is
/// matched by the whole string; the paise sit beside it.
Finder heroMoney(Paise p) {
  final text = formatRupees(p);
  final dot = text.lastIndexOf('.');
  final whole = dot < 0 ? text : text.substring(0, dot);
  return find.descendant(
    of: find.byType(HeroCard),
    matching: find.byWidgetPredicate(
      (w) => w is RollingNumber && w.text == whole,
    ),
  );
}

/// The big number while amounts are hidden.
final heroMasked = find.descendant(
  of: find.byType(HeroCard),
  matching: find.byWidgetPredicate(
    (w) => w is RollingNumber && w.text == maskedAmount,
  ),
);

/// The big number named [label], as a screen reader hears it.
Finder heroLabel(String label) =>
    find.byWidgetPredicate((w) => w is HeroCard && w.label == label);

/// Taps the other one of Spent and Received.
Future<void> swapSides(WidgetTester tester) async {
  final tabs = tester.widget<FincyTabs>(find.byType(FincyTabs));
  final other = find.byKey(ValueKey('home-tab-${1 - tabs.selected}'));
  await tester.ensureVisible(other);
  await tester.pump();
  await tester.tap(other);
}
