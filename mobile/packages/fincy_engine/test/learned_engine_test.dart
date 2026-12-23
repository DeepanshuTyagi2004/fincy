import 'package:drift/drift.dart' show Value;
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/store/database.dart';
import 'package:test/test.dart';

import 'support.dart';

/// Learned words and custom-category name words, end to end (decision #163).
void main() {
  late FincyEngine engine;
  late FincyDatabase db;
  final noon = DateTime.utc(2026, 12, 5, 6);
  var ref = 0;

  Future<void> open({Duration delay = Duration.zero}) async {
    engine = await openTestEngine(fullClassifyDelay: delay);
    db = engine.database;
  }

  setUp(open);
  tearDown(() => engine.close());

  /// A payment a message made: it has a source event, unlike a typed-in one.
  Future<int> add(
    String? name, {
    Direction direction = Direction.debit,
    int rupees = 100,
  }) async {
    final id = await db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            amountPaise: (rupees + ++ref) * 100,
            direction: direction.name,
            ledgerClass: direction == Direction.debit
                ? LedgerClass.spend.name
                : LedgerClass.income.name,
            occurredAt: noon.add(Duration(days: ref)),
            bank: 'HDFC',
            counterparty: Value(name),
            method: PaymentMethod.upi.name,
          ),
        );
    final event = await db
        .into(db.sourceEvents)
        .insert(
          SourceEventsCompanion.insert(
            sender: 'VM-HDFCBK',
            fingerprint: 'fp$ref',
            receivedAt: noon,
            outcome: 'parsed',
          ),
        );
    await db
        .into(db.txnEvents)
        .insert(TxnEventsCompanion.insert(txnId: id, eventId: event));
    return id;
  }

  Future<LedgerEntry> entry(int id) async =>
      (await engine.watchLedger().first).firstWhere((e) => e.id == id);

  Future<(String, CategorySource)> sorted(int id) async {
    final e = await entry(id);
    return (e.category, e.categorySource);
  }

  Future<(int, int, int)> twoTaught() async {
    final a = await add('ZORBLATT ONE');
    final b = await add('ZORBLATT TWO');
    final c = await add('ZORBLATT THREE');
    await engine.setCategory(a, 'food');
    await engine.setCategory(b, 'food');
    return (a, b, c);
  }

  test('two payees put in a category teach the word to a third', () async {
    final (_, _, third) = await twoTaught();
    expect(await sorted(third), ('food', CategorySource.learned));
  });

  test('one payee is not enough', () async {
    final a = await add('ZORBLATT ONE');
    final c = await add('ZORBLATT THREE');
    await engine.setCategory(a, 'food');
    expect(await sorted(c), ('other', CategorySource.none));
  });

  test('correcting one payee removes the learning', () async {
    final (a, _, third) = await twoTaught();
    await engine.setCategory(a, 'health');
    expect(await sorted(third), ('other', CategorySource.none));
    await engine.setCategory(a, 'food');
    expect(await sorted(third), ('food', CategorySource.learned));
  });

  test('a learned category never feeds learning', () async {
    final (_, _, third) = await twoTaught();
    final fourth = await add('ZORBLATT FOUR');
    expect(await sorted(third), ('food', CategorySource.learned));
    // Undo one of the two user choices: the learned rows must not keep
    // the word alive.
    final a = (await engine.watchLedger().first)
        .firstWhere((e) => e.counterparty == 'ZORBLATT ONE')
        .id;
    await engine.clearCategory(a);
    expect(await sorted(third), ('other', CategorySource.none));
    expect(await sorted(fourth), ('other', CategorySource.none));
  });

  test('a payment the user sorted is never changed', () async {
    final (_, _, third) = await twoTaught();
    await engine.setCategory(third, 'rent');
    expect(await sorted(third), ('rent', CategorySource.userTxn));
  });

  test('a rule sorts too and feeds learning', () async {
    final a = await add('ZORBLATT ONE');
    final b = await add('ZORBLATT TWO');
    final c = await add('ZORBLATT THREE');
    await engine.upsertRule('ZORBLATT ONE', 'food');
    await engine.upsertRule('ZORBLATT TWO', 'food');
    expect(await sorted(a), ('food', CategorySource.userRule));
    expect(await sorted(b), ('food', CategorySource.userRule));
    expect(await sorted(c), ('food', CategorySource.learned));
  });

  test('a credit is not learned', () async {
    await twoTaught();
    final credit = await add('ZORBLATT FIVE', direction: Direction.credit);
    expect(await sorted(credit), ('other', CategorySource.none));
  });

  test('a custom category name word sorts a shop', () async {
    final custom = await engine.createCategory(
      name: 'Zorblatt Care',
      icon: 'pets',
      colorIndex: 0,
    );
    final id = await add('SUNIL ZORBLATT HOUSE');
    await engine.reclassify();
    expect(await sorted(id), (custom.id, CategorySource.keyword));
  });

  test('the fast tier learns from the stored verdicts', () async {
    await engine.close();
    await open(delay: const Duration(hours: 1));
    await twoTaught();
    await engine.ingest([
      IncomingSms(
        sender: 'AD-HDFCBK',
        body: RawText(
          'Sent Rs.77.00\nFrom HDFC Bank A/C *1111\nTo ZORBLATT NINE\n'
          'On 05/12/26\nRef 400000000099\nNot You?\n'
          'Call 18002586161/SMS BLOCK UPI to 7308080808',
        ),
        receivedAt: noon,
        inboxId: 1,
      ),
    ]);
    expect(engine.fastClassifyRuns, greaterThan(0));
    final e = (await engine.watchLedger().first).firstWhere(
      (e) => e.counterparty == 'ZORBLATT NINE',
    );
    expect((e.category, e.categorySource), ('food', CategorySource.learned));
  });

  test('the fast tier agrees with the full classify', () async {
    await engine.close();
    await open(delay: const Duration(hours: 1));
    await twoTaught();
    await engine.ingest([
      IncomingSms(
        sender: 'AD-HDFCBK',
        body: RawText(
          'Sent Rs.77.00\nFrom HDFC Bank A/C *1111\nTo ZORBLATT NINE\n'
          'On 05/12/26\nRef 400000000098\nNot You?\n'
          'Call 18002586161/SMS BLOCK UPI to 7308080808',
        ),
        receivedAt: noon,
        inboxId: 2,
      ),
    ]);
    Future<LedgerEntry> nine() async => (await engine.watchLedger().first)
        .firstWhere((e) => e.counterparty == 'ZORBLATT NINE');
    final fast = await nine();
    await engine.reclassify();
    final full = await nine();
    expect(
      (fast.category, fast.categorySource),
      ('food', CategorySource.learned),
    );
    expect(
      (full.category, full.categorySource),
      (fast.category, fast.categorySource),
    );
  });

  test('deleting a custom category leaves no learned word on its id', () async {
    final custom = await engine.createCategory(
      name: 'Pets',
      icon: 'pets',
      colorIndex: 0,
    );
    final a = await add('ZORBLATT ONE');
    final b = await add('ZORBLATT TWO');
    final c = await add('ZORBLATT THREE');
    await engine.setCategory(a, custom.id);
    await engine.setCategory(b, custom.id);
    expect(await sorted(c), (custom.id, CategorySource.learned));
    await engine.deleteCategory(custom.id, moveTo: 'health');
    await engine.reclassify();
    expect(await sorted(c), ('health', CategorySource.learned));
    final all = await engine.watchLedger().first;
    expect(all.where((e) => e.category == custom.id), isEmpty);
  });

  test('shop-name prefix words are never learned', () async {
    final a = await add('SHREE KIRTAN');
    final b = await add('SHREE ENTERPRISE');
    final c = await add('SHREE MEDICAL STORE');
    await engine.setCategory(a, 'food');
    await engine.setCategory(b, 'food');
    expect(await sorted(c), ('health', CategorySource.keyword));
  });

  test('a surname is never learned', () async {
    final a = await add('MAHESH PRASAD');
    final b = await add('SUNDER PRASAD');
    final c = await add('DINESH PRASAD');
    await engine.setCategory(a, 'food');
    await engine.setCategory(b, 'food');
    expect(await sorted(c), ('other', CategorySource.none));
  });

  test('nothing is learned into personal_transfer', () async {
    final a = await add('ZORBLATT ONE');
    final b = await add('ZORBLATT TWO');
    final c = await add('ZORBLATT THREE');
    await engine.setCategory(a, 'personal_transfer');
    await engine.setCategory(b, 'personal_transfer');
    expect((await sorted(c)).$2, isNot(CategorySource.learned));
  });
}
