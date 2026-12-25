import 'dart:async';

import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/categories.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/app/subcategories.dart';
import 'package:fincy/features/alerts/alert_accepts.dart';
import 'package:fincy/features/alerts/payment_popup.dart';
import 'package:fincy/features/alerts/payment_alerts.dart';
import 'package:fincy/features/today/today_page.dart';
import 'package:fincy/features/transactions/insight_query.dart';
import 'package:fincy/features/transaction/category_sheet.dart';
import 'package:fincy/l10n/gen/app_localizations_en.dart';
import 'package:fincy/platform/contract.g.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/entries.dart';
import '../support/fake_api.dart';
import '../support/profile_harness.dart' hide settleReal;
import '../support/pump_fincy.dart';
import '../support/shell_harness.dart';
import 'alerts/alerts_harness.dart';
import 'today/today_harness.dart';

final _apply = Provider<Future<bool> Function()>(
  (ref) =>
      () => applyAlertAccepts(ref),
);

Finder _key(String key) => find.byKey(ValueKey(key));

/// Scrolls [finder] into view, taps it and lets the engine finish.
/// The control that opens a built-in row's subcategories.
Finder _open(String row) =>
    find.descendant(of: _key(row), matching: find.byIcon(Icons.chevron_right));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  // Twice: an answer's write starts when its card has flown off, and a query
  // made while it is still going waits for ever.
  await settleReal(tester);
  await settleReal(tester);
}

/// Types [name] in the open subcategory editor and saves it.
Future<void> _saveName(WidgetTester tester, String name) async {
  await tester.enterText(_key('subcategory-name'), name);
  await tester.pumpAndSettle();
  await _tap(tester, _key('subcategory-save'));
}

Future<LedgerEntry> _entry(
  WidgetTester tester,
  FincyEngine engine,
  int id,
) async => (await tester.runAsync(
  () => engine.watchLedger().first,
))!.firstWhere((e) => e.id == id);

Future<List<CategoryRule>> _rules(
  WidgetTester tester,
  FincyEngine engine,
) async => (await tester.runAsync(engine.rules))!;

/// The payment page of the Amazon payment with its category sheet open. It is
/// sorted as Shopping, so Shopping starts open.
Future<FincyEngine> _openSheet(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double textScale = 1,
  FincyEngine? on,
}) async {
  final engine = on ?? await openEngine(tester, messages: sampleMessages);
  await pumpApp(
    tester,
    engine,
    initialLocation: '/txn/3',
    reducedMotion: true,
    size: size,
    textScale: textScale,
  );
  await settleReal(tester);
  await _tap(tester, find.byKey(const ValueKey('txn-category')));
  return engine;
}

/// Today's deck on one payment, sorted by a rule as `transport/auto`.
Future<FincyEngine> _openSortedToday(WidgetTester tester) async {
  final engine = await openEngine(tester, messages: [known()]);
  final pattern = (await todayOf(tester, engine)).single.question.rulePattern!;
  await tester.runAsync(() => engine.upsertRule(pattern, 'transport/auto'));
  await mountToday(tester, const TodayPage(), engine: engine, scroll: false);
  await settleReal(tester);
  return engine;
}

/// The first widgets whose key starts with [prefix].
Finder _startsWith(String prefix) => find.byWidgetPredicate(
  (w) => switch (w.key) {
    ValueKey<String>(:final value) => value.startsWith(prefix),
    _ => false,
  },
);

/// A month of Transport with two subcategories and one payment with none.
final _rides = [
  entry(
    id: 1,
    counterparty: 'Ravi',
    paise: 40000,
    category: 'transport',
    subcategory: 'auto',
  ),
  entry(
    id: 2,
    counterparty: 'Uber',
    paise: 90000,
    category: 'transport',
    subcategory: 'cab',
  ),
  entry(id: 3, counterparty: 'Toll', paise: 12000, category: 'transport'),
  entry(id: 4, counterparty: 'Swiggy', paise: 5000, category: 'food'),
];

Finder _row(int id) => _key('txn-row-$id');

List<int> _shownRows() => [
  for (var id = 1; id <= 4; id++)
    if (_row(id).evaluate().isNotEmpty) id,
];

Future<void> _openRides(
  WidgetTester tester, {
  String at = '/transactions',
  List<LedgerEntry>? entries,
  Size size = const Size(390, 2000),
  double textScale = 1,
}) async {
  final engine = await openEngine(tester);
  await pumpApp(
    tester,
    engine,
    initialLocation: at,
    reducedMotion: true,
    size: size,
    textScale: textScale,
    overrides: [ledgerOf(entries ?? _rides)],
  );
  await settleReal(tester);
}

/// The payment count on the month card.
Finder _count(int n) => find.descendant(
  of: _key('transactions-month-card'),
  matching: find.text('$n'),
);

void main() {
  void clear() {
    CustomCategories.clear();
    CustomSubcategories.clear();
  }

  setUp(clear);
  tearDown(clear);

  final l10n = AppLocalizationsEn();

  test('every built-in subcategory has its own label', () {
    for (final MapEntry(key: category, value: keys)
        in subcategoryKeys.entries) {
      final labels = [
        for (final k in keys) subcategoryLabel(l10n, category, k),
      ];
      expect(labels, isNot(contains(l10n.categoryOther)), reason: category);
      expect(labels.toSet(), hasLength(keys.length), reason: category);
    }
    expect(subcategoryLabel(l10n, 'insurance', 'health'), 'Health');
    expect(subcategoryLabel(l10n, 'pets', 'food'), 'Food');
    expect(subcategoryLabel(l10n, 'loan_emi', 'home'), 'Home loan');
    expect(subcategoryLabel(l10n, 'shopping', 'home'), 'Home');
  });

  shellTest('a category with subcategories opens them and picks nothing; one '
      'with none is picked at once', (tester) async {
    final engine = await _openSheet(tester);
    // The current category starts open.
    expect(_key('sub-shopping-clothes'), findsOneWidget);
    await _tap(tester, _key('cat-transport'));
    expect(_key('sub-shopping-clothes'), findsNothing);
    expect(_key('sub-just-transport'), findsOneWidget);
    expect(_key('sub-transport-auto'), findsOneWidget);
    expect(await _rules(tester, engine), isEmpty);
    await _tap(tester, _key('cat-transport'));
    expect(_key('sub-just-transport'), findsNothing);

    await _tap(tester, _key('cat-gifts'));
    expect((await _rules(tester, engine)).single.pick, 'gifts');
  });

  shellTest('the chips expose which one is current and whether a row is open', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _openSheet(tester);
    expect(
      tester.getSemantics(_key('sub-just-shopping')),
      matchesSemantics(
        label: 'Just Shopping',
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        hasEnabledState: true,
        isEnabled: true,
        isInMutuallyExclusiveGroup: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(_key('cat-shopping')),
      isSemantics(hasExpandedState: true, isExpanded: true),
    );
    expect(
      tester.getSemantics(_key('cat-transport')),
      isSemantics(hasExpandedState: true, isExpanded: false),
    );
    expect(
      tester.getSize(_key('sub-just-shopping')).height,
      greaterThanOrEqualTo(48),
    );
    handle.dispose();
  });

  shellTest(
    'the payment page changes to Transport · Auto, writes the rule with '
    'it, and Undo restores',
    (tester) async {
      final engine = await _openSheet(tester);
      await _tap(tester, _key('cat-transport'));
      await _tap(tester, _key('sub-transport-auto'));
      expect((await _rules(tester, engine)).single.pick, 'transport/auto');
      expect((await _entry(tester, engine, 3)).pick, 'transport/auto');
      expect(find.textContaining('are now Transport · Auto'), findsOneWidget);
      expect(find.text('Transport · Auto'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await settleReal(tester);
      expect(await _rules(tester, engine), isEmpty);
      expect((await _entry(tester, engine, 3)).pick, 'shopping');
    },
  );

  for (final reduced in [true, false]) {
    shellTest('switching from an open box above keeps the tapped category and '
        'its box in view (reduced motion: $reduced)', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/txn/3',
        reducedMotion: reduced,
      );
      await settleReal(tester);
      await _tap(tester, _key('txn-category'));
      // Shopping is open; Travel is lines below it.
      await _tap(tester, _key('cat-travel'));
      await tester.pumpAndSettle();
      expect(_key('sub-box-shopping'), findsNothing);
      expect(_key('cat-travel').hitTestable(), findsOneWidget);
      expect(_key('sub-just-travel').hitTestable(), findsOneWidget);
      expect(_key('sub-add-travel').hitTestable(), findsOneWidget);
    });
  }

  shellTest('"Just Transport" picks the plain category', (tester) async {
    final engine = await _openSheet(tester);
    await _tap(tester, _key('cat-scope'));
    await _tap(tester, _key('cat-transport'));
    await _tap(tester, _key('sub-just-transport'));
    expect((await _entry(tester, engine, 3)).pick, 'transport');
    expect(await _rules(tester, engine), isEmpty);
  });

  shellTest('search finds a subcategory and picks it in one tap', (
    tester,
  ) async {
    final engine = await _openSheet(tester);
    await tester.enterText(_key('cat-search'), 'auto');
    await tester.pumpAndSettle();
    expect(find.text('Transport · Auto'), findsOneWidget);
    await _tap(tester, _key('cat-transport/auto'));
    expect((await _rules(tester, engine)).single.pick, 'transport/auto');
  });

  shellTest('"+ Add" makes a subcategory, picks it and lists it next time; a '
      'taken name shows the error', (tester) async {
    final engine = await _openSheet(tester);
    await _tap(tester, _key('cat-transport'));
    await _tap(tester, _key('sub-add-transport'));
    // A built-in name of this category is taken.
    await _saveName(tester, 'auto');
    expect(find.text(l10n.categoryErrorDuplicate), findsOneWidget);
    await _saveName(tester, ' ');
    expect(find.text(l10n.categoryErrorEmpty), findsOneWidget);
    await _saveName(tester, 'Office cab');

    final made = (await tester.runAsync(engine.customSubcategories))!.single;
    expect(made.name, 'Office cab');
    expect((await _rules(tester, engine)).single.pick, 'transport/${made.id}');

    await _tap(tester, find.byKey(const ValueKey('txn-category')));
    // Transport is now current, so it is open.
    expect(_key('sub-transport-${made.id}'), findsOneWidget);
    await _tap(tester, _key('sub-add-transport'));
    await _saveName(tester, 'office CAB');
    expect(find.text(l10n.categoryErrorDuplicate), findsOneWidget);
    expect(await tester.runAsync(engine.customSubcategories), hasLength(1));
  });

  shellTest('a dismissed editor picks nothing', (tester) async {
    final engine = await _openSheet(tester);
    await _tap(tester, _key('sub-add-shopping'));
    await tester.tapAt(const Offset(10, 10));
    await settleReal(tester);
    expect(await tester.runAsync(engine.customSubcategories), isEmpty);
    expect(await _rules(tester, engine), isEmpty);
  });

  shellTest('an own category with subcategories opens them under the pills', (
    tester,
  ) async {
    final engine = await openEngine(tester, messages: sampleMessages);
    final hobby = (await tester.runAsync(
      () => engine.createCategory(name: 'Hobby', icon: 'pets', colorIndex: 2),
    ))!;
    final paint = (await tester.runAsync(
      () => engine.createSubcategory(category: hobby.id, name: 'Paint'),
    ))!;
    await _openSheet(tester, on: engine);
    await _tap(tester, _key('cat-pill-${hobby.id}'));
    expect(await _rules(tester, engine), isEmpty);
    await _tap(tester, _key('sub-${hobby.id}-${paint.id}'));
    expect(
      (await _rules(tester, engine)).single.pick,
      '${hobby.id}/${paint.id}',
    );

    await _tap(tester, find.byKey(const ValueKey('txn-category')));
    await _tap(tester, _key('sub-add-${hobby.id}'));
    await _saveName(tester, 'Clay');
    final clay = (await tester.runAsync(
      engine.customSubcategories,
    ))!.firstWhere((s) => s.name == 'Clay');
    expect(
      (await _rules(tester, engine)).single.pick,
      '${hobby.id}/${clay.id}',
    );
  });

  shellTest('Just paid: a subcategory pick answers and stores it', (
    tester,
  ) async {
    final engine = await openEngine(tester, messages: unbrandedMessages);
    await pumpApp(
      tester,
      engine,
      initialLocation: '/just-paid',
      reducedMotion: true,
      size: const Size(390, 1600),
    );
    await settleReal(tester);
    await _tap(
      tester,
      _startsWith('change-').evaluate().isEmpty
          ? _startsWith('pick-').first
          : _startsWith('change-').first,
    );
    await _tap(tester, _key('cat-transport'));
    // The chips on Transport's own line stay; its box is right under them.
    final chip = tester.getRect(_key('cat-transport'));
    final box = tester.getRect(_key('sub-box-transport'));
    expect(box.top - chip.bottom, inInclusiveRange(0, 12));
    expect(
      _startsWith('cat-').evaluate().where(
        (e) => tester.getTopLeft(find.byWidget(e.widget)).dy >= box.bottom,
      ),
      isNotEmpty,
    );
    await _tap(tester, _key('sub-transport-auto'));
    expect((await _rules(tester, engine)).single.pick, 'transport/auto');
  });

  shellTest('Today: Yes on a sorted payment keeps its subcategory', (
    tester,
  ) async {
    final engine = await _openSortedToday(tester);
    expect(find.textContaining('Transport · Auto'), findsOneWidget);
    await _tap(tester, _key('today-looks-right'));
    expect(await todayOf(tester, engine), isEmpty);
    expect((await _rules(tester, engine)).single.pick, 'transport/auto');
  });

  /// The popup on a payment sorted by a rule as [sub] of
  /// Transport, with the choices open.
  Future<FincyEngine> openChoices(WidgetTester tester, {String? own}) async {
    final engine = await openEngine(tester, messages: [known()]);
    final payment = (await todayOf(tester, engine)).single;
    var sub = 'auto';
    if (own != null) {
      sub = (await tester.runAsync(
        () => engine.createSubcategory(category: 'transport', name: own),
      ))!.id;
    }
    await tester.runAsync(
      () => engine.upsertRule(payment.question.rulePattern!, 'transport/$sub'),
    );
    await mountToday(
      tester,
      PaymentPopup(
        txnId: payment.entry.id,
        action: PopupAction.change,
        onClose: () {},
        onOpenApp: (_) {},
      ),
      engine: engine,
      // No app above it, as in the popup's own window: the screen itself must
      // load the user's own subcategories.
      scroll: false,
      overrides: [initialAuthStateProvider.overrideWithValue(const Ready())],
    );
    await settleReal(tester);
    return engine;
  }

  shellTest('the popup: a sorted payment opens on its own subcategory', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final engine = await openChoices(tester);
    expect(
      tester.getSemantics(_key('back-chip-transport')),
      isSemantics(isSelected: true, isExpanded: true),
    );
    final chip = _key('sub-transport-auto');
    expect(
      tester.getSemantics(chip),
      isSemantics(label: 'Auto', isSelected: true),
    );
    await _tap(tester, chip);
    expect((await _rules(tester, engine)).single.pick, 'transport/auto');
    handle.dispose();
  });

  shellTest("the popup names the user's own subcategory", (tester) async {
    await openChoices(tester, own: 'Office cab');
    expect(find.text('Office cab'), findsWidgets);
  });

  shellTest('the why line of a merchant names its subcategory', (tester) async {
    await _openRides(
      tester,
      at: '/txn/1',
      entries: [
        entry(
          id: 1,
          counterparty: 'DMRC',
          merchantName: 'Delhi Metro',
          category: 'transport',
          subcategory: 'metro',
          categorySource: CategorySource.merchant,
        ),
      ],
    );
    expect(find.text('Delhi Metro · Transport · Metro'), findsOneWidget);
  });

  shellTest('a selected own subcategory that is deleted means any', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final engine = await openEngine(tester);
    final made = (await tester.runAsync(
      () => engine.createSubcategory(category: 'transport', name: 'Ferry'),
    ))!;
    await pumpApp(
      tester,
      engine,
      initialLocation: '/transactions',
      reducedMotion: true,
      size: const Size(390, 2000),
      overrides: [
        ledgerOf([
          entry(id: 1, category: 'transport', subcategory: made.id),
          entry(id: 2, category: 'transport'),
        ]),
      ],
    );
    await settleReal(tester);
    await _tap(tester, _key('transactions-filter'));
    await _tap(tester, _key('category-transport'));
    await _tap(tester, _key('sub-filter-${made.id}'));
    expect(_shownRows(), [1]);
    // As the app does it: started outside runAsync, so the queries the app's
    // streams make meanwhile can run.
    final deleted = engine.deleteSubcategory(made.id);
    await settleReal(tester);
    await settleReal(tester);
    await deleted;
    expect(_shownRows(), [1, 2]);
    expect(
      tester.getSemantics(_key('sub-filter-all')),
      isSemantics(isSelected: true),
    );
    handle.dispose();
  });

  shellTest("the third row's All says which category", (tester) async {
    await _openRides(tester);
    await _tap(tester, _key('transactions-filter'));
    await _tap(tester, _key('category-transport'));
    expect(
      find.descendant(
        of: _key('sub-filter-all'),
        matching: find.text('All Transport'),
      ),
      findsOneWidget,
    );
  });

  shellTest('the chip never joins the linked category to another one\'s '
      'subcategory', (tester) async {
    await _openRides(
      tester,
      at: Routes.transactionsFiltered(
        filters: insightQuery(const InsightFilters(categories: {'transport'})),
        sub: 'auto',
      ),
    );
    Finder chip(String text) => find.descendant(
      of: _key('transactions-linked-chip'),
      matching: find.text(text),
    );
    expect(chip('Transport · Auto'), findsOneWidget);
    await _tap(tester, _key('transactions-filter'));
    await _tap(tester, _key('category-travel'));
    await _tap(tester, _key('sub-filter-bus'));
    expect(chip('Transport'), findsOneWidget);
    await _tap(tester, _key('category-transport'));
    await _tap(tester, _key('sub-filter-cab'));
    expect(chip('Transport · Cab'), findsOneWidget);
  });

  test('a notification offers the subcategory, and its Yes keeps it', () async {
    final rig = await openRig(todaySms([5]));
    final p = (await rig.engine.alertPlan(now: () => alertsNow)).show.single;
    await rig.engine.createSubcategory(category: 'gifts', name: 'Birthday');
    final made = (await rig.engine.customSubcategories()).single;
    await rig.engine.upsertRule(p.question.rulePattern!, 'gifts/${made.id}');
    await rig.container.read(paymentAlertsProvider).sync();

    final alert = rig.host.postedBatches.last.alerts.single;
    expect(alert.acceptCategory, 'gifts/${made.id}');
    expect(alert.subText, 'Gifts · Birthday');

    rig.host.accepts.add(
      AlertAcceptMsg(txnId: alert.txnId, category: alert.acceptCategory!),
    );
    expect(await rig.container.read(_apply)(), true);
    expect((await rig.engine.rules()).single.pick, 'gifts/${made.id}');
    expect((await rig.engine.alertPlan(now: () => alertsNow)).show, isEmpty);
  });

  shellTest('Settings: add the first subcategory to Gifts, rename it, delete '
      'it; its payment then reads Gifts', (tester) async {
    final engine = await openEngine(tester, messages: sampleMessages);
    await ProfileRig(
      FakeApi(),
    ).pump(tester, engine, location: '/settings/categories');
    await _tap(tester, _open('builtin-gifts'));
    expect(find.text(l10n.subcategoryEmpty), findsOneWidget);
    await _tap(tester, _key('subcategory-add'));
    await _saveName(tester, 'Birthday');
    var made = (await tester.runAsync(engine.customSubcategories))!.single;
    expect((made.category, made.name), ('gifts', 'Birthday'));
    expect(find.text('Birthday'), findsOneWidget);

    // The page watches the ledger, so the write runs beside the screen's own
    // reads: inside runAsync it would wait for them for ever.
    var written = false;
    unawaited(
      engine.setCategory(3, 'gifts/${made.id}').then((_) => written = true),
    );
    for (var i = 0; i < 20 && !written; i++) {
      await settleReal(tester);
    }
    expect(written, isTrue);
    await _tap(tester, find.byTooltip('Edit Birthday'));
    await _saveName(tester, 'Wedding');
    made = (await tester.runAsync(engine.customSubcategories))!.single;
    expect(made.name, 'Wedding');
    expect(categoryLabel(l10n, 'gifts/${made.id}'), 'Gifts · Wedding');

    await _tap(tester, find.byTooltip('Delete Wedding'));
    expect(find.text(l10n.subcategoryDeleteStays('Gifts')), findsOneWidget);
    await _tap(tester, find.text('Cancel'));
    expect(await tester.runAsync(engine.customSubcategories), hasLength(1));
    await _tap(tester, find.byTooltip('Delete Wedding'));
    await _tap(tester, find.text(l10n.subcategoryDeleteAction));
    expect(await tester.runAsync(engine.customSubcategories), isEmpty);
    expect(find.text('Wedding'), findsNothing);
    final entry = await _entry(tester, engine, 3);
    expect(categoryLabel(l10n, entry.pick), 'Gifts');
  });

  shellTest(
    'Settings: built-in subcategories are listed plain; an own category '
    'has its own button, at 320 wide and text scale 2',
    (tester) async {
      final engine = await openEngine(tester);
      await tester.runAsync(
        () => engine.createCategory(name: 'Hobby', icon: 'pets', colorIndex: 2),
      );
      await ProfileRig(FakeApi()).pump(
        tester,
        engine,
        location: '/settings/categories',
        size: smallPhone,
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      await _tap(tester, find.byTooltip('Subcategories of Hobby'));
      expect(_key('subcategory-add'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await settleReal(tester);
      await tester.scrollUntilVisible(
        _key('builtin-transport'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await _tap(tester, _open('builtin-transport'));
      expect(find.text('Bike taxi'), findsOneWidget);
      expect(find.byTooltip('Delete Auto'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  shellTest('Settings: a rename cannot take a built-in name, and a failed save '
      'says so', (tester) async {
    final engine = await openEngine(tester);
    await tester.runAsync(
      () => engine.createSubcategory(category: 'transport', name: 'Ferry'),
    );
    await ProfileRig(
      FakeApi(),
    ).pump(tester, engine, location: '/settings/categories');
    await tester.scrollUntilVisible(
      _key('builtin-transport'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await _tap(tester, _open('builtin-transport'));
    await _tap(tester, find.byTooltip('Edit Ferry'));
    await _saveName(tester, 'Metro');
    expect(find.text(l10n.categoryErrorDuplicate), findsOneWidget);
    await tester.runAsync(
      () => engine.database.customStatement('DROP TABLE custom_subcategories'),
    );
    await _saveName(tester, 'Boat');
    expect(find.text(l10n.profileActionFailed), findsOneWidget);
  });

  shellTest('the open sheet has no overflow on a small phone with large text', (
    tester,
  ) async {
    await _openSheet(tester, size: smallPhone, textScale: 2);
    await _tap(tester, _key('cat-transport'));
    await tester.ensureVisible(_key('sub-add-transport'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  shellTest('add expense: the chosen category shows its chips; Food · Cafe is '
      'saved, titled Food', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(tester, engine, initialLocation: '/add', reducedMotion: true);
    await settleReal(tester);
    // The chips leave the whole keypad on screen.
    for (final key in ['amount-key-0', 'amount-key-⌫']) {
      expect(_key(key).hitTestable(), findsOneWidget);
    }
    await _tap(tester, _key('sub-food-cafe'));
    await _tap(tester, _key('amount-key-5'));
    await _tap(tester, _key('add-save'));
    final entry = (await tester.runAsync(
      () => engine.watchLedger().first,
    ))!.single;
    expect(entry.pick, 'food/cafe');
    expect(entry.counterparty, 'Food');
  });

  shellTest('add expense: "+ Add" selects the new subcategory', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(tester, engine, initialLocation: '/add', reducedMotion: true);
    await settleReal(tester);
    await _tap(tester, _key('sub-add-food'));
    await _saveName(tester, 'Tiffin');
    await _tap(tester, _key('amount-key-5'));
    await _tap(tester, _key('add-save'));
    final made = (await tester.runAsync(engine.customSubcategories))!.single;
    final entry = (await tester.runAsync(
      () => engine.watchLedger().first,
    ))!.single;
    expect(entry.pick, 'food/${made.id}');
  });

  shellTest('rules page shows the subcategory of a rule', (tester) async {
    final engine = await openEngine(tester);
    await tester.runAsync(() => engine.upsertRule('vet', 'pets/vet'));
    await ProfileRig(FakeApi()).pump(tester, engine, location: '/rules');
    expect(find.text('Pets · Vet'), findsOneWidget);
  });

  testWidgets('the pattern picker offers main categories only', (tester) async {
    String? picked;
    await pumpFincy(
      tester,
      rank: const [],
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => picked = await showCategoryPicker(context),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(_key('cat-food'));
    await tester.pumpAndSettle();
    expect(picked, 'food');
  });

  shellTest('rows and the payment page read the category and subcategory', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _openRides(tester);
    expect(find.textContaining('Transport · Auto'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('Ravi.*Transport · Auto')),
      findsOneWidget,
    );
    await _tap(tester, _row(1));
    expect(find.text('Transport · Auto'), findsOneWidget);
    handle.dispose();
  });

  shellTest('a chosen category filters by subcategory, and another category '
      'clears it', (tester) async {
    final handle = tester.ensureSemantics();
    await _openRides(tester);
    expect(_key('sub-filter-all'), findsNothing);
    await _tap(tester, _key('transactions-filter'));
    await _tap(tester, _key('category-transport'));
    expect(_shownRows(), [1, 2, 3]);
    expect(
      tester.getSemantics(_key('sub-filter-all')),
      isSemantics(hasSelectedState: true, isSelected: true),
    );
    await _tap(tester, _key('sub-filter-auto'));
    expect(_shownRows(), [1]);
    expect(_count(1), findsOneWidget);
    expect(
      tester.getSemantics(_key('sub-filter-auto')),
      isSemantics(hasSelectedState: true, isSelected: true),
    );
    expect(tester.getSize(_key('sub-filter-auto')).height, greaterThan(47));
    await _tap(tester, _key('sub-filter-none'));
    expect(_shownRows(), [3]);
    await _tap(tester, _key('category-food'));
    expect(_shownRows(), [4]);
    await _tap(tester, _key('category-transport'));
    expect(_shownRows(), [1, 2, 3]);
    await _tap(tester, _key('sub-filter-auto'));
    await _tap(tester, _key('sub-filter-all'));
    expect(_shownRows(), [1, 2, 3]);
    // A category with no subcategories has no third row.
    handle.dispose();
  });

  shellTest('search finds a payment by its subcategory', (tester) async {
    await _openRides(tester);
    await tester.enterText(_key('transactions-search'), 'auto');
    await tester.pumpAndSettle();
    expect(_shownRows(), [1]);
  });

  shellTest('the breakdown splits a slice, and each row opens exactly its '
      'payments', (tester) async {
    await _openRides(tester, at: '/insights/category?key=transport');
    Finder line(String key) => _key('slice-sub-$key');
    final tops = [
      for (final k in ['cab', 'auto', 'none']) tester.getTopLeft(line(k)).dy,
    ];
    expect(tops, orderedEquals([...tops]..sort()));
    for (final (key, name, money, rows) in [
      ('cab', 'Cab', '₹900', [2]),
      ('auto', 'Auto', '₹400', [1]),
      ('none', 'Not set', '₹120', [3]),
    ]) {
      expect(
        find.descendant(of: line(key), matching: find.text(name)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: line(key), matching: find.text(money)),
        findsOneWidget,
      );
      expect(tester.getSize(line(key)).height, greaterThanOrEqualTo(48));
      await _tap(tester, line(key));
      expect(_shownRows(), rows);
      expect(find.textContaining('Transport · $name'), findsWidgets);
      // The chip is the way out of the slice.
      expect(_key('transactions-linked-chip'), findsOneWidget);
      await _tap(tester, find.byType(BackButtonIcon).first);
    }
    // Food has no subcategories, so no rows.
    GoRouter.of(
      tester.element(find.byType(Scaffold).first),
    ).go('/insights/category?key=food');
    await settleReal(tester);
    expect(line('none'), findsNothing);
  });

  for (final at in [
    '/transactions',
    '/insights/category?key=transport',
    '/txn/1',
  ]) {
    shellTest('$at fits a small phone at twice the text size', (tester) async {
      await _openRides(
        tester,
        at: at == '/transactions'
            ? Routes.transactionsFiltered(category: 'transport', sub: 'auto')
            : at,
        entries: [
          entry(
            id: 1,
            counterparty: 'A very long auto driver name indeed',
            paise: 123456789,
            category: 'transport',
            subcategory: 'bike_taxi',
          ),
        ],
        size: smallPhone,
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      if (at.startsWith('/insights')) {
        await tester.scrollUntilVisible(
          _key('slice-sub-bike_taxi'),
          100,
          scrollable: find.byType(Scrollable).first,
        );
        await settleReal(tester);
        expect(tester.takeException(), isNull);
      }
    });
  }

  for (final count in [8, 2]) {
    shellTest('$count subcategories: searched from 8 on', (tester) async {
      final engine = await openEngine(tester);
      for (var i = 0; i < count; i++) {
        final made = (await tester.runAsync(
          () => engine.createSubcategory(
            category: count < 8 ? 'gifts' : 'food',
            name: 'Sub $i',
          ),
        ))!;
        CustomSubcategories.put(made);
      }
      await ProfileRig(FakeApi()).pump(
        tester,
        engine,
        location: '/settings/categories',
        size: const Size(390, 2400),
      );
      await _tap(tester, _open(count < 8 ? 'builtin-gifts' : 'builtin-food'));
      final sheet = find.byType(BottomSheet);
      final field = find.descendant(
        of: sheet,
        matching: find.byKey(const ValueKey('list-search')),
      );
      if (count < 8) {
        expect(field, findsNothing);
        return;
      }
      await tester.enterText(field, 'sub 3');
      await tester.pumpAndSettle();
      expect(find.text('Sub 3'), findsOneWidget);
      expect(find.text('Sub 4'), findsNothing);
      await tester.enterText(field, 'zzz');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('list-search-none')), findsOneWidget);
    });
  }
}
