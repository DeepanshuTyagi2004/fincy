import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/features/home/home_states.dart';
import 'package:fincy/features/home/home_wave.dart';
import 'package:fincy/features/insights/save_tip_card.dart';
import 'package:fincy/features/linked/linked_group_widgets.dart';
import 'package:fincy/features/shell/chooser.dart';
import 'package:fincy/features/splits/more_sheet.dart';
import 'package:fincy/features/splits/split_form_popup.dart';
import 'package:fincy/features/transaction/category_sheet.dart';
import 'package:fincy/features/transaction/income_guess.dart';
import 'package:fincy/features/transaction/payment_detail_parts.dart';
import 'package:fincy/features/transaction/transaction_row.dart';
import 'package:fincy/widgets/amount_text.dart';
import 'package:fincy/widgets/fincy_toggle.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/entries.dart';
import '../support/pump_fincy.dart';

const _small = Size(320, 640);

Future<void> _pump(WidgetTester tester, Widget child, {double scale = 2}) =>
    pumpFincy(
      tester,
      ProviderScope(
        child: Scaffold(body: SingleChildScrollView(child: child)),
      ),
      size: _small,
      textScale: scale,
    );

/// Opens [show] from a button at large text.
Future<void> _sheet(
  WidgetTester tester,
  void Function(BuildContext) show,
) async {
  await pumpFincy(
    tester,
    Builder(
      builder: (context) =>
          TextButton(onPressed: () => show(context), child: const Text('open')),
    ),
    size: _small,
    textScale: 2,
    rank: const [],
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

/// Whether [text] is laid out with a line break inside a word.
bool _breaksAWord(WidgetTester tester, String text) {
  final p = tester.renderObject<RenderParagraph>(
    find.descendant(
      of: find.text(text, findRichText: true),
      matching: find.byType(RichText),
      matchRoot: true,
    ),
  );
  for (var i = 1; i < text.length; i++) {
    if (' -'.contains(text[i]) || ' -'.contains(text[i - 1])) continue;
    double top(int at) => p
        .getBoxesForSelection(
          TextSelection(baseOffset: at, extentOffset: at + 1),
        )
        .first
        .top;
    if ((top(i) - top(i - 1)).abs() > 1) return true;
  }
  return false;
}

void main() {
  // Where a word breaks depends on the real letters.
  setUpAll(() async {
    final font = FontLoader('Geist');
    for (final w in ['Light', 'Regular', 'Medium', 'SemiBold', 'Bold']) {
      font.addFont(rootBundle.load('assets/fonts/Geist-$w.ttf'));
    }
    await font.load();
  });

  testWidgets('a payment row puts its amount under the name', (tester) async {
    Widget row() => TransactionRow(
      entry: entry(counterparty: 'Sharma Tea Stall', paise: 12345600),
      now: DateTime.utc(2026, 12, 8),
      swipeToSplit: false,
    );
    Rect of(Finder f) => tester.getRect(f);
    final name = find.text('Sharma Tea Stall');
    await _pump(tester, row(), scale: 1);
    expect(
      of(find.byType(AmountText)).left,
      greaterThan(of(name).left + of(name).width / 2),
    );
    await _pump(tester, row());
    expect(of(find.byType(AmountText)).top, greaterThan(of(name).bottom));
    expect(of(find.byType(AmountText)).left, of(name).left);
    // Half the screen or more is the name's.
    expect(of(name).width, greaterThan(_small.width / 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a guessed income keeps its amount in line with the name', (
    tester,
  ) async {
    await _pump(
      tester,
      TransactionRow(
        entry: entry(counterparty: 'ACME PVT LTD', direction: Direction.credit),
        now: DateTime.utc(2026, 12, 8),
        swipeToSplit: false,
      ),
    );
    final confirm = tester.getRect(find.byType(GuessConfirmButton));
    final amount = tester.getRect(find.byType(AmountText));
    expect(amount.left, tester.getRect(find.text('ACME PVT LTD')).left);
    expect(confirm.left, greaterThanOrEqualTo(amount.right));
  });

  testWidgets('the empty month is one word on one line', (tester) async {
    await pumpFincy(
      tester,
      const Scaffold(
        body: HomeEmpty(month: 'December', title: 'Quiet', message: 'None'),
      ),
      size: _small,
      textScale: 2,
    );
    expect(_breaksAWord(tester, 'December'), isFalse);
  });

  testWidgets('a day label gives way to Today when they would touch', (
    tester,
  ) async {
    Widget wave() => HomeWave(
      month: (year: 2026, month: 12),
      today: 11,
      payments: [entry()],
      picked: null,
      onPicked: (_) {},
      received: false,
      dayAmount: (_) => const Paise(0),
    );
    await _pump(tester, wave(), scale: 1);
    expect(find.text('15'), findsOneWidget);
    await _pump(tester, wave());
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('15'), findsNothing);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('31'), findsOneWidget);
  });

  testWidgets('a tip has its amount under its title', (tester) async {
    await _pump(
      tester,
      SaveTipCard(
        tip: const SavingsTip(
          kind: TipKind.foodDelivery,
          subject: 'delivery',
          monthlySaving: Paise(542900),
          evidenceTxnIds: [1],
          facts: {'count': 16, 'totalPaise': 640000},
        ),
        onSeePayments: () {},
        onDismiss: () {},
      ),
    );
    final amount = tester.getRect(find.text('₹5,429'));
    final title = tester.getRect(find.byType(Text).first);
    expect(amount.top, greaterThanOrEqualTo(title.bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the add sheet puts its two tiles in one column', (tester) async {
    final shown = AnimationController(vsync: tester, value: 1);
    addTearDown(shown.dispose);
    await pumpFincy(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: Chooser(
            animation: shown,
            recents: const [],
            onChip: (_) {},
            onSplit: () {},
            onAddExpense: () {},
            onAddReceived: () {},
            onImport: () {},
            onClose: () {},
          ),
        ),
      ),
      size: _small,
      textScale: 2,
    );
    for (final label in ['Add a payment', 'Add money received']) {
      expect(_breaksAWord(tester, label), isFalse, reason: label);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('the More sheet has one tile to a line', (tester) async {
    await _sheet(
      tester,
      (context) => showMoreSheet(
        context,
        entry: entry(),
        transfer: false,
        unsure: false,
        canExclude: true,
      ),
    );
    for (final e in tester.widgetList<Text>(find.byType(Text))) {
      if (e.data case final label?
          when label != 'open' && find.text(label).evaluate().length == 1) {
        expect(_breaksAWord(tester, label), isFalse, reason: label);
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('the remember switch goes under its words', (tester) async {
    await _sheet(tester, (context) => showCategorySheet(context, entry()));
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('cat-scope')),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    final words = tester.getRect(find.textContaining('Remember'));
    final toggle = tester.getRect(
      find.ancestor(
        of: find.byKey(const ValueKey('cat-scope')),
        matching: find.byType(FincyToggle),
        matchRoot: true,
      ),
    );
    expect(toggle.top, greaterThanOrEqualTo(words.bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a payment detail has its value under its name', (tester) async {
    await _pump(
      tester,
      const DetailRow(label: 'Received in', value: 'HDFC account 4521'),
    );
    expect(_breaksAWord(tester, 'Received in'), isFalse);
    expect(
      tester.getRect(find.text('HDFC account 4521')).top,
      greaterThanOrEqualTo(tester.getRect(find.text('Received in')).bottom),
    );
  });

  testWidgets('the split step head keeps to two lines and drops its facts', (
    tester,
  ) async {
    Widget head() => SplitPopupHeader(
      title: 'Split a very long shop name in the middle of the city market',
      sourceLine: 'Paid by UPI on 8 Dec',
      editing: false,
      amountField: const SizedBox(),
      onEdit: () {},
      onClose: () {},
    );
    await _pump(tester, head(), scale: 1);
    expect(find.text('Paid by UPI on 8 Dec'), findsOneWidget);
    await _pump(tester, head());
    expect(find.text('Paid by UPI on 8 Dec'), findsNothing);
    expect(
      tester.widget<Text>(find.textContaining('Split a very')).maxLines,
      Sizes.payeeMaxLines,
    );
    expect(tester.takeException(), isNull);
  });

  for (final ticked in [true, false]) {
    testWidgets('a big linked payment fits (ticked: $ticked)', (tester) async {
      await _pump(
        tester,
        Padding(
          padding: const EdgeInsets.all(32),
          child: LinkedPaymentRow(
            entry: entry(paise: 123456789),
            title: 'Paid Ravi',
            ticked: ticked,
            onToggle: () {},
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(find.byType(AmountText)).top,
        greaterThan(tester.getRect(find.text('Paid Ravi')).bottom),
      );
    });
  }
}
