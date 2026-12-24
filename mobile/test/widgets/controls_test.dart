import 'dart:ui' show Tristate;

import 'package:fincy/app/theme/control_tokens.dart';
import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/app/theme/fincy_theme.dart';
import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/widgets/app_tile.dart';
import 'package:fincy/widgets/control_tap.dart';
import 'package:fincy/widgets/fincy_badge.dart';
import 'package:fincy/widgets/fincy_check.dart';
import 'package:fincy/widgets/fincy_chip.dart';
import 'package:fincy/widgets/fincy_icon_button.dart';
import 'package:fincy/widgets/fincy_segmented.dart';
import 'package:fincy/widgets/fincy_tabs.dart';
import 'package:fincy/widgets/fincy_toggle.dart';
import 'package:fincy/widgets/list_row.dart';
import 'package:fincy/widgets/screen_header.dart';
import 'package:fincy/widgets/search_field.dart';
import 'package:fincy/widgets/section_header.dart';
import 'package:fincy/widgets/step_numeral.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

Widget _page(Widget child) => Scaffold(body: Center(child: child));

/// Every new control at once, with long words.
Widget _all() => Scaffold(
  body: ListView(
    children: [
      const FincyScreenHeader(
        title: 'A very long page title that has to wrap over lines',
      ),
      FincyScreenHeader(
        title: 'Insights',
        root: true,
        action: FincyIconButton(
          icon: Icons.calendar_today,
          label: 'Calendar',
          onPressed: () {},
        ),
      ),
      FincyTabs(
        labels: const ['Spent', 'Received'],
        selected: 0,
        onChanged: (_) {},
      ),
      FincySegmented(
        labels: const ['Equally', 'Exact amounts', 'Percent'],
        selected: 2,
        onChanged: (_) {},
      ),
      SectionHeader(
        title: 'A section title long enough to wrap',
        total: '₹99,99,99,999',
        actionLabel: 'New group',
        onAction: () {},
      ),
      ListRow(
        title: 'Security',
        subtitle: 'App lock is on',
        leading: const FincyAppTile.face('Riya Shah'),
        trailing: FincyToggle(value: true, onChanged: (_) {}, label: 'Lock'),
        chevron: true,
      ),
      Wrap(
        children: [
          FincyChip(
            label: 'A very long category name that must wrap inside a chip',
            category: 'food',
            icon: Icons.restaurant,
            onTap: () {},
          ),
        ],
      ),
      const FincySearchField(hint: 'Name or category, or a very long hint'),
      const StepNumeral(step: 3, total: 7),
      FincyCheck(value: false, onChanged: (_) {}, label: 'Karan'),
      const FincyBadge(1000),
    ],
  ),
);

void main() {
  test('the theme compares equal between builds, so it never re-animates', () {
    expect(FincyTheme.dark(), FincyTheme.dark());
    expect(FincyTheme.light(), FincyTheme.light());
  });

  testWidgets('Material chips, ticks and switches take the look and both '
      'themes blend', (tester) async {
    Widget page() => Scaffold(
      body: Column(
        children: [
          FilterChip(
            label: const Text('On'),
            selected: true,
            onSelected: (_) {},
          ),
          FilterChip(label: const Text('Off'), onSelected: (_) {}),
          Checkbox(value: true, onChanged: (_) {}),
          Switch(value: true, onChanged: (_) {}),
          const TextField(decoration: InputDecoration(labelText: 'Name')),
        ],
      ),
    );
    Color label(String text) =>
        DefaultTextStyle.of(tester.element(find.text(text))).style.color!;
    await pumpFincy(tester, page());
    expect(label('On').toARGB32(), FincyColors.dark.page.toARGB32());
    expect(label('Off').toARGB32(), FincyColors.dark.text.toARGB32());
    await pumpFincy(tester, page(), dark: false);
    expect(tester.takeException(), isNull);
    expect(label('Off').toARGB32(), FincyColors.light.text.toARGB32());
  });

  testWidgets('switching dark to light and back animates without an error', (
    tester,
  ) async {
    Widget page() => Scaffold(
      body: Column(
        children: [
          FilterChip(
            label: const Text('A'),
            selected: true,
            onSelected: (_) {},
          ),
          FilterChip(label: const Text('B'), onSelected: (_) {}),
          Checkbox(value: true, onChanged: (_) {}),
          Checkbox(value: false, onChanged: (_) {}),
          Switch(value: true, onChanged: (_) {}),
          Switch(value: false, onChanged: (_) {}),
          const TextField(
            decoration: InputDecoration(labelText: 'Name', errorText: 'No'),
          ),
          FincyToggle(value: true, onChanged: (_) {}, label: 'Lock'),
        ],
      ),
    );
    await pumpFincy(tester, page());
    for (final dark in [false, true]) {
      await pumpFincy(tester, page(), dark: dark, settle: false);
      for (var frame = 0; frame < 10; frame++) {
        await tester.pump(const Duration(milliseconds: 30));
        expect(tester.takeException(), isNull, reason: 'frame $frame');
      }
    }
  });

  for (final dark in [true, false]) {
    testWidgets('all controls fit 320 wide at 2.0 (dark: $dark)', (
      tester,
    ) async {
      await pumpFincy(
        tester,
        _all(),
        dark: dark,
        textScale: 2,
        size: smallPhone,
        padding: notch,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('icon button: 48 dp, label, badge value, disabled', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await pumpFincy(
      tester,
      _page(
        FincyIconButton(
          icon: Icons.notifications_none,
          label: 'Inbox',
          badge: 3,
          badgeLabel: '3 new',
          onPressed: () => taps++,
        ),
      ),
    );
    expect(
      tester.getSize(find.byType(FincyIconButton)),
      const Size.square(Space.minTarget),
    );
    expect(find.text('3'), findsOneWidget);
    final node = tester.getSemantics(find.byType(FincyIconButton));
    expect(node.label, 'Inbox');
    expect(node.value, '3 new');
    await tester.tap(find.byType(FincyIconButton));
    expect(taps, 1);
    await pumpFincy(
      tester,
      _page(
        const FincyIconButton(
          icon: Icons.share,
          label: 'Share',
          onPressed: null,
        ),
      ),
    );
    expect(
      tester
          .getSemantics(find.byType(FincyIconButton))
          .flagsCollection
          .isEnabled,
      Tristate.isFalse,
    );
    handle.dispose();
  });

  testWidgets('a badge caps at 99+', (tester) async {
    await pumpFincy(tester, _page(const FincyBadge(100)));
    expect(find.text('99+'), findsOneWidget);
  });

  testWidgets('toggle is a switch: flips, speaks, disables', (tester) async {
    final handle = tester.ensureSemantics();
    final changes = <bool>[];
    await pumpFincy(
      tester,
      _page(FincyToggle(value: false, onChanged: changes.add, label: 'Lock')),
    );
    expect(find.text('Off'), findsOneWidget);
    expect(find.text('On'), findsOneWidget);
    expect(
      tester.getSize(find.byType(FincyToggle)).height,
      greaterThanOrEqualTo(Space.minTarget),
    );
    final node = tester.getSemantics(find.byType(FincyToggle));
    expect(node.label, 'Lock');
    expect(node.flagsCollection.isToggled, Tristate.isFalse);
    await tester.tap(find.byType(FincyToggle));
    expect(changes, [true]);
    await pumpFincy(
      tester,
      _page(const FincyToggle(value: true, onChanged: null, label: 'Lock')),
    );
    await tester.tap(find.byType(FincyToggle), warnIfMissed: false);
    expect(changes, [true]);
    handle.dispose();
  });

  testWidgets('check ticks and unticks; a chosen radio stays', (tester) async {
    final handle = tester.ensureSemantics();
    final changes = <bool>[];
    await pumpFincy(
      tester,
      _page(FincyCheck(value: true, onChanged: changes.add, label: 'Neha')),
    );
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    var node = tester.getSemantics(find.byType(FincyCheck));
    expect(node.flagsCollection.isChecked.toString(), contains('isTrue'));
    expect(node.flagsCollection.isInMutuallyExclusiveGroup, isFalse);
    expect(
      tester.getSize(find.byType(FincyCheck)).shortestSide,
      greaterThanOrEqualTo(Space.minTarget),
    );
    await tester.tap(find.byType(FincyCheck));
    expect(changes, [false]);

    await pumpFincy(
      tester,
      _page(
        FincyCheck(
          value: true,
          radio: true,
          onChanged: changes.add,
          label: 'Neha',
        ),
      ),
    );
    node = tester.getSemantics(find.byType(FincyCheck));
    expect(node.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
    await tester.tap(find.byType(FincyCheck));
    expect(changes, [false, true]);
    handle.dispose();
  });

  testWidgets('chip: tint, solid when selected, category colour, on ask', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    Color fill() => tester
        .widgetList<DecoratedBox>(
          find.descendant(
            of: find.byType(FincyChip),
            matching: find.byType(DecoratedBox),
          ),
        )
        .map((d) => d.decoration)
        .whereType<BoxDecoration>()
        .map((d) => d.color)
        .nonNulls
        .single;
    Widget chip(bool selected, [String? category = 'food']) => _page(
      FincyChip(
        label: 'Food',
        category: category,
        selected: selected,
        single: true,
        onTap: () => taps++,
      ),
    );
    final food = FincyColors.dark.category('food');

    await pumpFincy(tester, chip(true));
    expect(fill(), food.dye);
    expect(tester.widget<Text>(find.text('Food')).style!.color, food.onDye);
    var node = tester.getSemantics(find.byType(FincyChip));
    expect(node.flagsCollection.isSelected, Tristate.isTrue);
    expect(node.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
    await tester.tap(find.text('Food'));
    expect(taps, 1);
    expect(
      tester.getSize(find.byType(FincyChip)).height,
      greaterThanOrEqualTo(Space.minTarget),
    );

    await pumpFincy(tester, chip(false));
    expect(fill(), isNot(food.dye));
    node = tester.getSemantics(find.byType(FincyChip));
    expect(node.flagsCollection.isSelected, Tristate.isFalse);

    await pumpFincy(tester, OnAskCard(child: chip(true, null)));
    expect(fill(), FincyColors.dark.askInk);
    handle.dispose();
  });

  testWidgets('tabs choose by word and say which is chosen', (tester) async {
    final handle = tester.ensureSemantics();
    final changes = <int>[];
    await pumpFincy(
      tester,
      _page(
        FincyTabs(
          labels: const ['Spent', 'Received'],
          selected: 0,
          onChanged: changes.add,
        ),
      ),
    );
    Color tone(String word) =>
        tester.widget<Text>(find.text(word)).style!.color!;
    expect(tone('Spent'), FincyColors.dark.text);
    expect(tone('Received'), isNot(FincyColors.dark.text));
    expect(
      tester
          .getSemantics(find.byKey(const ValueKey('tab-0')))
          .flagsCollection
          .isSelected,
      Tristate.isTrue,
    );
    await tester.tap(find.text('Received'));
    expect(changes, [1]);
    handle.dispose();
  });

  testWidgets('segment underline sits under the chosen word, RTL too', (
    tester,
  ) async {
    Widget control(TextDirection direction) => _page(
      Directionality(
        textDirection: direction,
        child: FincySegmented(
          labels: const ['Week', 'Month'],
          selected: 0,
          onChanged: (_) {},
        ),
      ),
    );
    for (final direction in TextDirection.values) {
      await pumpFincy(tester, control(direction));
      final line = tester.getRect(find.byKey(const ValueKey('segment-pill')));
      expect(line.height, ControlTokens.underline);
      expect(
        line.center.dx,
        closeTo(tester.getCenter(find.text('Week')).dx, 1),
      );
    }
  });

  testWidgets('search clears and reports the empty text', (tester) async {
    final heard = <String>[];
    await pumpFincy(
      tester,
      _page(FincySearchField(hint: 'Search', onChanged: heard.add)),
    );
    expect(find.byIcon(Icons.close_rounded), findsNothing);
    await tester.enterText(find.byType(TextField), 'uber');
    await tester.pump();
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pump();
    expect(heard, ['uber', '']);
    expect(find.text('uber'), findsNothing);
    expect(find.byIcon(Icons.close_rounded), findsNothing);
  });

  testWidgets('app tile: initial, icon on tint, broken logo falls back', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      _page(
        const Column(
          children: [
            FincyAppTile.face('Riya Shah'),
            FincyAppTile.icon(Icons.restaurant, category: 'food'),
            FincyAppTile.logo('assets/none.png', name: 'Uber'),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('R'), findsOneWidget);
    expect(find.text('U'), findsOneWidget);
    expect(
      tester.widget<Icon>(find.byIcon(Icons.restaurant)).color,
      FincyColors.dark.category('food').dye,
    );
    expect(
      tester.getSize(find.byType(FincyAppTile).first),
      const Size.square(ControlTokens.tile),
    );
  });

  testWidgets('step numeral reads as one sentence', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpFincy(tester, _page(const StepNumeral(step: 3, total: 7)));
    expect(find.bySemanticsLabel('Step 3 of 7'), findsOneWidget);
    expect(find.text('3 of 7', findRichText: true), findsOneWidget);
    handle.dispose();
  });

  testWidgets('section total and top bar layouts', (tester) async {
    await pumpFincy(
      tester,
      const Scaffold(
        body: Column(
          children: [
            SectionHeader(title: 'Today', total: '₹960'),
            FincyScreenHeader(title: 'Milestones'),
          ],
        ),
      ),
    );
    expect(tester.getTopRight(find.text('₹960')).dx, closeTo(390, 1));
    final back = tester.getRect(find.byType(BackButton));
    final title = tester.getRect(find.text('Milestones'));
    expect(back.size, const Size.square(Space.minTarget));
    expect(title.top, greaterThanOrEqualTo(back.bottom));
    expect(title.left, Space.screen);
  });
}
