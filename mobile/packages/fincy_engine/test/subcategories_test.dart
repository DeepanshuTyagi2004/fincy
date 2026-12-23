import 'dart:io';

import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/classify/merchants.dart' show categoryKeys;
import 'package:test/test.dart';

import 'support.dart';

/// Subcategories: an optional second layer under a spending category.
void main() {
  // A recent time, so the payments fall in one known month.
  final at = DateTime.utc(2026, 12, 5, 10);
  var ref = 400000000000;
  var inbox = 0;

  IncomingSms paid(int rupees, String to, {DateTime? when}) => IncomingSms(
    sender: 'AD-HDFCBK',
    body: RawText(
      'Sent Rs.$rupees.00\nFrom HDFC Bank A/C *1111\nTo $to\n'
      'On 05/12/26\nRef ${++ref}\nNot You?\n'
      'Call 18002586161/SMS BLOCK UPI to 7308080808',
    ),
    receivedAt: when ?? at,
    inboxId: ++inbox,
  );

  late FincyEngine engine;

  setUp(() async => engine = await openTestEngine());
  tearDown(() => engine.close());

  Future<List<LedgerEntry>> ledger() => engine.watchLedger().first;

  Future<LedgerEntry> entry(int id) async =>
      (await ledger()).singleWhere((e) => e.id == id);

  /// Ingests one payment to [to] and returns its id.
  Future<int> pay(int rupees, {String to = 'RAMESH KUMAR'}) async {
    await engine.ingest([
      paid(rupees, to, when: at.add(Duration(hours: rupees))),
    ]);
    return (await ledger())
        .singleWhere((e) => e.amount.value == rupees * 100)
        .id;
  }

  Future<(String, String?)> sorted(int id) async {
    final e = await entry(id);
    return (e.category, e.subcategory);
  }

  Future<CustomSubcategory> make(
    String name, {
    String category = 'transport',
  }) => engine.createSubcategory(category: category, name: name);

  Future<void> expectProblem(Future<Object?> call, CategoryProblem problem) =>
      expectLater(
        call,
        throwsA(
          isA<CategoryException>().having((e) => e.problem, 'problem', problem),
        ),
      );

  test(
    'a pick puts the payment in the category with its subcategory',
    () async {
      final id = await pay(101);
      await engine.setCategory(id, ' Transport/Auto ');
      final e = await entry(id);
      expect(e.category, 'transport');
      expect(e.subcategory, 'auto');
      expect(e.pick, 'transport/auto');
      expect(splitPick(e.pick), (category: 'transport', subcategory: 'auto'));
      expect(splitPick('food'), (category: 'food', subcategory: null));
      expect(pickOf('food', null), 'food');
    },
  );

  test('always remembers the subcategory for the payee', () async {
    await engine.close();
    engine = await openTestEngine(fullClassifyDelay: const Duration(hours: 1));
    final first = await pay(101);
    final second = await pay(102);
    await engine.reclassify();

    await engine.upsertRule('ramesh kumar', 'transport/auto');
    expect(await sorted(first), ('transport', 'auto'));
    expect(await sorted(second), ('transport', 'auto'));
    final rule = (await engine.rules()).single;
    expect((rule.category, rule.subcategory), ('transport', 'auto'));
    expect(rule.pick, 'transport/auto');

    engine.fastClassifyRuns = 0;
    final later = await pay(103);
    expect(engine.fastClassifyRuns, 1);
    expect(await sorted(later), ('transport', 'auto'));
  });

  test('a payment not yet classified takes the rule\'s subcategory', () async {
    final id = await pay(101);
    await engine.upsertRule('ramesh kumar', 'transport/auto');
    await engine.database.delete(engine.database.txnClassification).go();
    expect(await sorted(id), ('transport', 'auto'));
  });

  test("the payment's own plain category wins over the payee's "
      'subcategory', () async {
    final id = await pay(101);
    await engine.upsertRule('ramesh kumar', 'transport/auto');
    await engine.setCategory(id, 'transport');
    expect(await sorted(id), ('transport', null));
  });

  test('a new rule takes over the payment it was answered on', () async {
    final id = await pay(101);
    await engine.setCategory(id, 'transport/cab');
    await engine.upsertRule(
      'ramesh kumar',
      'transport/auto',
      correctedTxnId: id,
    );
    expect(await sorted(id), ('transport', 'auto'));
  });

  test('a rule that cannot match the answered payment gives it the '
      'pick', () async {
    final id = await pay(101);
    await engine.setCategory(id, 'transport/cab');
    await engine.upsertRule('someone else', 'food/cafe', correctedTxnId: id);
    expect(await sorted(id), ('food', 'cafe'));
  });

  test('undo restores the earlier subcategory of one payment', () async {
    final id = await pay(101);
    await engine.setCategory(id, 'transport/cab');
    final before = await engine.captureAnswer(id);
    await engine.setCategory(id, 'transport/auto');
    await engine.restoreAnswer(before);
    expect(await sorted(id), ('transport', 'cab'));
  });

  test('undo restores the earlier subcategory of a rule', () async {
    final id = await pay(101);
    await engine.upsertRule('ramesh kumar', 'transport/cab');
    final before = await engine.captureAnswer(id, pattern: 'ramesh kumar');
    await engine.upsertRule('ramesh kumar', 'transport/auto');
    await engine.restoreAnswer(before);
    expect((await engine.rules()).single.pick, 'transport/cab');
    expect(await sorted(id), ('transport', 'cab'));
  });

  test('a hand-added expense keeps its subcategory', () async {
    final id = await engine.addManualExpense(
      amount: const Paise(5000),
      occurredAt: at,
      label: 'Station ride',
      category: 'transport/auto',
    );
    expect(await sorted(id), ('transport', 'auto'));
  });

  test("the cash part of a split takes its payment's subcategory", () async {
    final id = await pay(101);
    await engine.setCategory(id, 'transport/auto');
    await engine.setSplitShare(
      id,
      splitId: 's1',
      myShare: const Paise(15000),
      splitAmount: const Paise(20000),
    );
    final cash = (await ledger()).singleWhere((e) => e.cashPartOf == id);
    expect((cash.category, cash.subcategory), ('transport', 'auto'));
  });

  test('totals and budgets count the main category', () async {
    final id = await pay(101);
    await engine.setCategory(id, 'transport/auto');
    await engine.setBudget(category: 'transport', monthlyPaise: 100000);
    final usage = await engine.budgetUsage(2026, 12);
    expect(usage.single.spent, const Paise(10100));
  });

  test('own subcategories: create, rename, delete', () async {
    final id = await pay(101);
    final other = await pay(102, to: 'SURESH RAO');
    final made = await make('  Share   auto ');
    expect(made.id, matches(RegExp(r'^custom:[0-9a-f-]{36}$')));
    expect((made.category, made.name), ('transport', 'Share auto'));
    await expectProblem(make('share AUTO'), CategoryProblem.duplicate);
    await expectProblem(
      engine.createSubcategory(
        category: 'transport',
        name: 'Auto',
        reservedNames: {'Auto'},
      ),
      CategoryProblem.duplicate,
    );
    await expectProblem(make(' '), CategoryProblem.empty);
    await expectProblem(make('x' * 25), CategoryProblem.tooLong);
    final elsewhere = await make('Share auto', category: 'travel');

    await engine.renameSubcategory(made.id, name: 'share auto');
    final second = await make('Ferry');
    await expectProblem(
      engine.renameSubcategory(second.id, name: 'Share Auto'),
      CategoryProblem.duplicate,
    );
    expect(
      [for (final s in await engine.customSubcategories()) s.name],
      ['share auto', 'Share auto', 'Ferry'],
    );
    expect(await engine.watchCustomSubcategories().first, hasLength(3));

    await engine.setCategory(id, pickOf('transport', made.id));
    await engine.upsertRule('suresh rao', pickOf('transport', made.id));
    expect(await sorted(id), ('transport', made.id));
    expect(await sorted(other), ('transport', made.id));

    await engine.deleteSubcategory(made.id);
    expect(await sorted(id), ('transport', null));
    expect(await sorted(other), ('transport', null));
    expect((await engine.rules()).single.pick, 'transport');
    expect(
      [for (final s in await engine.customSubcategories()) s.id],
      [elsewhere.id, second.id],
    );
    await expectProblem(
      engine.deleteSubcategory(made.id),
      CategoryProblem.unknown,
    );
    await expectProblem(
      engine.renameSubcategory(made.id, name: 'Tempo'),
      CategoryProblem.unknown,
    );
  });

  test('a single-purpose merchant fills its subcategory', () async {
    final metro = await pay(101, to: 'DMRC');
    final uber = await pay(102, to: 'UBER INDIA');
    expect(await sorted(metro), ('transport', 'metro'));
    expect(await sorted(uber), ('transport', null));
  });

  test("a plain choice wins over the merchant's subcategory", () async {
    final paidOnce = await pay(101, to: 'DMRC');
    final byRule = await pay(102, to: 'BMRCL');
    await engine.setCategory(paidOnce, 'transport');
    await engine.upsertRule('bmrcl', 'transport');
    expect(await sorted(paidOnce), ('transport', null));
    expect(await sorted(byRule), ('transport', null));
  });

  test('a subcategory needs a spending category that exists', () async {
    await expectProblem(
      make('Bonus', category: 'salary'),
      CategoryProblem.unknown,
    );
    await expectProblem(
      make('Tempo', category: 'custom:gone'),
      CategoryProblem.unknown,
    );
    final pets = await engine.createCategory(
      name: 'Aquarium',
      icon: 'pets',
      colorIndex: 0,
    );
    expect((await make('Fish', category: pets.id)).category, pets.id);
  });

  test('deleting a category deletes its subcategories', () async {
    final boats = await engine.createCategory(
      name: 'Boating',
      icon: 'pets',
      colorIndex: 0,
    );
    final ferry = await make('Ferry', category: boats.id);
    final kept = await make('Share auto');
    final id = await pay(101);
    final other = await pay(102, to: 'SURESH RAO');
    await engine.setCategory(id, pickOf(boats.id, ferry.id));
    await engine.upsertRule('suresh rao', pickOf(boats.id, ferry.id));

    await engine.deleteCategory(boats.id, moveTo: 'travel');

    expect(await sorted(id), ('travel', null));
    expect(await sorted(other), ('travel', null));
    expect((await engine.rules()).single.pick, 'travel');
    expect((await engine.customSubcategories()).single.id, kept.id);
  });

  test('a pick with an empty part or on income is refused', () async {
    final id = await pay(101);
    for (final pick in ['transport/', '/auto', ' / ', 'salary/bonus']) {
      await expectLater(engine.setCategory(id, pick), throwsArgumentError);
      await expectLater(
        engine.upsertRule('ramesh kumar', pick),
        throwsArgumentError,
      );
      await expectLater(
        engine.addManualExpense(
          amount: const Paise(100),
          occurredAt: at,
          label: 'x',
          category: pick,
        ),
        throwsArgumentError,
      );
    }
    expect(await engine.rules(), isEmpty);
    expect(await ledger(), hasLength(1));
  });

  test('wipe clears the subcategories the user made', () async {
    await make('Share auto');
    await engine.wipe();
    expect(await engine.customSubcategories(), isEmpty);
  });

  test('the registry is given the main category only', () {
    expect(registryCategory('transport/custom:1'), 'transport');
    expect(registryCategory('custom:1/custom:2'), isNull);
  });

  // Stored choices and rules hold these keys, so none may change or go.
  test('the catalog is the one in the spec', () {
    const table = {
      'food': 'delivery restaurant cafe snacks',
      'groceries': 'quick_delivery fruit_veg dairy meat_fish',
      'transport': 'auto cab bike_taxi metro bus train parking_toll rental',
      'fuel': 'petrol diesel cng ev_charging',
      'shopping': 'clothes electronics home jewellery online',
      'rent': 'house pg_hostel maintenance deposit',
      'utilities': 'electricity water gas',
      'subscriptions': 'video music apps news',
      'entertainment': 'movies games events outings',
      'travel': 'flights hotels train bus tours',
      'health': 'doctor medicine tests hospital',
      'investments': 'mutual_funds stocks gold deposits',
      'phone_internet': 'mobile broadband tv',
      'education': 'fees courses books',
      'personal_care': 'salon spa cosmetics',
      'fitness': 'gym sports yoga',
      'home_care': 'repairs furniture appliances',
      'household_help': 'maid cook laundry',
      'vehicle': 'service wash parts',
      'kids': 'school toys childcare',
      'pets': 'food vet grooming',
      'insurance': 'health life vehicle',
      'loan_emi': 'home vehicle personal card',
      'taxes_fees': 'income_tax bank_charges fines',
    };
    expect(subcategoryKeys, {
      for (final MapEntry(:key, :value) in table.entries) key: value.split(' '),
    });
    expect(categoryKeys, containsAll(subcategoryKeys.keys));
  });

  test("a ledger from before gets its merchants' subcategories on the first "
      'read, once', () async {
    final dir = Directory.systemTemp.createTempSync('fincy_subs');
    addTearDown(() => dir.deleteSync(recursive: true));
    Future<FincyEngine> open() => FincyEngine.open(
      executor: NativeDatabase(File('${dir.path}/db')),
      parserBundleJson: bundleJson(),
      merchantsJson: merchantsJson(),
      shopWordsJson: shopWordsJson(),
      fingerprintKey: List<int>.generate(32, (i) => i),
      fullClassifyDelay: Duration.zero,
    );
    var old = await open();
    // An empty ledger has nothing to fill.
    await old.monthSummary(2026, 12);
    expect(old.classifyRuns, 0);
    await old.ingest([paid(101, 'SWIGGY')]);
    // As v14 left it.
    await old.database.customStatement(
      'UPDATE txn_classification SET subcategory = NULL',
    );
    await old.database.customStatement(
      "DELETE FROM cursors WHERE name = 'subcategoriesFilled'",
    );
    await old.close();

    old = await open();
    await old.monthSummary(2026, 12);
    expect((await old.watchLedger().first).single.pick, 'food/delivery');
    expect(old.classifyRuns, 1);
    await old.close();

    old = await open();
    await old.monthSummary(2026, 12);
    expect(old.classifyRuns, 0);
    await old.close();
  });
}
