import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/widgets/fincy_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

const _bodyKey = Key('body');
const _navKey = Key('nav');
const _fabKey = Key('fab');

Widget _scaffold({bool nav = false, bool fab = false, Widget? background}) =>
    FincyScaffold(
      body: const SizedBox.expand(key: _bodyKey),
      bottomNav: nav
          ? const SizedBox(key: _navKey, width: double.infinity, height: 56)
          : null,
      floating: fab ? const SizedBox.square(key: _fabKey, dimension: 56) : null,
      background: background,
    );

void main() {
  testWidgets('body starts below the notch and reaches the screen end', (
    tester,
  ) async {
    await pumpFincy(tester, _scaffold(), padding: notch);
    final body = tester.getRect(find.byKey(_bodyKey));
    expect(body.top, 59);
    expect(body.bottom, 844); // scrolls to the edge; FincyContentInset has 34
    expect(body.width, 390);
  });

  testWidgets('a screen reader does not find the page itself to tap', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpFincy(
      tester,
      const FincyScaffold(body: Center(child: Text('Add a payment'))),
    );
    expect(
      tester.getSemantics(find.text('Add a payment')),
      isNot(isSemantics(hasTapAction: true)),
    );
    semantics.dispose();
  });

  testWidgets('bottom nav floats over the body, which keeps its full height', (
    tester,
  ) async {
    await pumpFincy(tester, _scaffold(nav: true), padding: notch);
    expect(tester.getRect(find.byKey(_navKey)).bottom, 844 - 34);
    expect(tester.getRect(find.byKey(_bodyKey)).bottom, 844);
    expect(tester.getRect(find.byKey(_bodyKey)).top, 59);
  });

  testWidgets('content inset is nav height plus home indicator', (
    tester,
  ) async {
    double? inset;
    Widget probe() => Builder(
      builder: (context) {
        inset = FincyContentInset.of(context);
        return const SizedBox.expand();
      },
    );
    await pumpFincy(
      tester,
      FincyScaffold(
        body: probe(),
        bottomNav: const SizedBox(height: 56, width: double.infinity),
      ),
      padding: notch,
    );
    expect(inset, 56 + 34);
    await pumpFincy(tester, FincyScaffold(body: probe()), padding: notch);
    expect(inset, 34);
    // Same inset reaches a resized nav.
    await pumpFincy(
      tester,
      FincyScaffold(
        body: probe(),
        bottomNav: const SizedBox(height: 80, width: double.infinity),
      ),
      padding: notch,
    );
    expect(inset, 80 + 34);
  });

  testWidgets('outside a scaffold the inset is 0', (tester) async {
    double? inset;
    await pumpFincy(
      tester,
      Builder(
        builder: (context) {
          inset = FincyContentInset.of(context);
          return const SizedBox();
        },
      ),
    );
    expect(inset, 0);
  });

  testWidgets('floating action clears the nav, or the home indicator alone', (
    tester,
  ) async {
    await pumpFincy(tester, _scaffold(nav: true, fab: true), padding: notch);
    expect(
      tester.getRect(find.byKey(_fabKey)).bottom,
      lessThanOrEqualTo(844 - 34 - 56),
    );
    await pumpFincy(tester, _scaffold(fab: true), padding: notch);
    expect(
      tester.getRect(find.byKey(_fabKey)).bottom,
      lessThanOrEqualTo(844 - 34),
    );
  });

  testWidgets('content is capped at 600 wide and centred', (tester) async {
    await pumpFincy(tester, _scaffold(nav: true), size: const Size(1000, 800));
    final body = tester.getRect(find.byKey(_bodyKey));
    expect(body.width, 600);
    expect(body.left, 200);
    final nav = tester.getRect(find.byKey(_navKey));
    expect(nav.width, 600);
    expect(nav.left, 200);
  });

  testWidgets('keyboard shrinks the body and drops the home indicator gap', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      _scaffold(),
      padding: notch,
      viewInsets: const EdgeInsets.only(bottom: 300),
    );
    expect(tester.getRect(find.byKey(_bodyKey)).bottom, 844 - 300);
  });

  testWidgets('tapping outside a field dismisses the keyboard', (tester) async {
    await pumpFincy(
      tester,
      const FincyScaffold(
        body: Column(
          children: [
            TextField(),
            Expanded(child: SizedBox.expand()),
          ],
        ),
      ),
    );
    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.hasPrimaryFocus, isTrue);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );
    await tester.tapAt(const Offset(200, 600));
    await tester.pump();
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isFalse,
    );
  });

  testWidgets('background runs under the status bar', (tester) async {
    await pumpFincy(
      tester,
      _scaffold(background: const SizedBox.expand(key: Key('bg'))),
      padding: notch,
    );
    final bg = tester.getRect(find.byKey(const Key('bg')));
    expect(bg.top, 0);
    expect(bg.bottom, 844);
  });

  for (final dark in [true, false]) {
    testWidgets('system bar icons follow the theme (dark: $dark)', (
      tester,
    ) async {
      await pumpFincy(tester, _scaffold(), dark: dark);
      final style = tester
          .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
            find
                .byWidgetPredicate(
                  (w) => w is AnnotatedRegion<SystemUiOverlayStyle>,
                )
                .first,
          )
          .value;
      expect(
        style.statusBarIconBrightness,
        dark ? Brightness.light : Brightness.dark,
      );
      expect(
        style.systemNavigationBarIconBrightness,
        dark ? Brightness.light : Brightness.dark,
      );
      expect(style.statusBarColor!.a, 0);
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        (dark ? FincyColors.dark : FincyColors.light).bg,
      );
    });
  }

  testWidgets('renders at 320 x 568, text scale 2.0, notch, nav and fab', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      _scaffold(nav: true, fab: true),
      textScale: 2,
      size: smallPhone,
      padding: notch,
    );
    expect(tester.takeException(), isNull);
  });
}
