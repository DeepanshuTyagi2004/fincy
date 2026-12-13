import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/store/database.dart';
import 'package:test/test.dart';

import 'support.dart';

/// What a row calls its payee (#102), the brand colour (#101) and where its
/// SMS sits in the inbox (#59).
void main() {
  late FincyEngine engine;
  late FincyDatabase db;

  setUp(() async {
    engine = await FincyEngine.open(
      executor: NativeDatabase.memory(),
      parserBundleJson: bundleJson(),
      merchantsJson: merchantsJson(),
      shopWordsJson: shopWordsJson(),
      fingerprintKey: List<int>.generate(32, (i) => i),
    );
    db = engine.database;
  });
  tearDown(() => engine.close());

  final fixtures = loadFixtures();
  Map<String, Object?> fixture(String name) =>
      fixtures.firstWhere((f) => f['name'] == name);

  Future<List<LedgerEntry>> ledger() => engine.watchLedger().first;

  Future<int> addTxn(
    Direction direction,
    DateTime at, {
    required String bank,
    String? account,
    String? counterparty,
  }) => db
      .into(db.transactions)
      .insert(
        TransactionsCompanion.insert(
          amountPaise: 600000,
          direction: direction.name,
          ledgerClass: direction == Direction.debit
              ? LedgerClass.spend.name
              : LedgerClass.income.name,
          occurredAt: at,
          bank: bank,
          accountLast4: Value(account),
          counterparty: Value(counterparty),
          method: PaymentMethod.upi.name,
        ),
      );

  test('a known counterparty is the label', () async {
    await engine.ingest([smsFromFixture(fixture('hdfc_upi_sent'))]);
    final label = (await ledger()).single.payeeLabel;
    expect(label.kind, PayeeLabelKind.payee);
    expect(label.name, 'SWIGGY');
  });

  test('both legs of a self-transfer name the other account', () async {
    final noon = DateTime.utc(2026, 12, 7, 6);
    final debit = await addTxn(
      Direction.debit,
      noon,
      bank: 'HDFC',
      account: '6033',
    );
    final credit = await addTxn(
      Direction.credit,
      noon.add(const Duration(minutes: 2)),
      bank: 'slice',
      account: '9326',
    );
    await engine.reclassify();
    final entries = await ledger();

    final received = entries.firstWhere((e) => e.id == credit).payeeLabel;
    expect(received.kind, PayeeLabelKind.transferFrom);
    expect(received.name, 'HDFC');
    expect(received.last4, '6033');
    final sent = entries.firstWhere((e) => e.id == debit).payeeLabel;
    expect(sent.kind, PayeeLabelKind.transferTo);
    expect(sent.name, 'slice');
    expect(sent.last4, '9326');
  });

  test('a card bill with no payee is named after the issuer', () async {
    await engine.ingest([smsFromFixture(fixture('hdfc_card_payment'))]);
    final label = (await ledger()).single.payeeLabel;
    expect(label.kind, PayeeLabelKind.cardBill);
    expect(label.name, 'HDFC');
  });

  test('else the method and the bank', () async {
    await engine.ingest([smsFromFixture(fixture('canara_debited'))]);
    final label = (await ledger()).single.payeeLabel;
    expect(label.kind, PayeeLabelKind.method);
    expect(label.method, PaymentMethod.other);
    expect(label.name, 'Canara');
  });

  test('a typed-in entry with no label is manual', () {
    final entry = LedgerEntry(
      id: 1,
      amount: const Paise(100),
      direction: Direction.debit,
      ledgerClass: LedgerClass.spend,
      occurredAt: DateTime.utc(2026, 12, 7),
      bank: manualBank,
      method: PaymentMethod.other,
      channels: const {},
    );
    expect(entry.payeeLabel.kind, PayeeLabelKind.manual);
  });

  test('a typed-in entry on a real bank is manual too', () {
    final entry = LedgerEntry(
      id: 1,
      amount: const Paise(100),
      direction: Direction.credit,
      ledgerClass: LedgerClass.income,
      occurredAt: DateTime.utc(2026, 12, 7),
      bank: 'Canara',
      accountLast4: '111',
      method: PaymentMethod.other,
      channels: const {},
    );
    expect(entry.payeeLabel.kind, PayeeLabelKind.manual);
  });

  test('a matched merchant brings its id and brand colour', () async {
    await engine.ingest([smsFromFixture(fixture('hdfc_upi_sent'))]);
    final entry = (await ledger()).single;
    expect(entry.merchantId, 'swiggy');
    expect(entry.merchantColor, 0xFFFC8019);
  });

  group('sourceSmsOf', () {
    test('gives the inbox id and received time, not the text', () async {
      final base = smsFromFixture(fixture('hdfc_upi_sent'));
      await engine.ingest([
        IncomingSms(
          sender: base.sender,
          body: base.body,
          receivedAt: base.receivedAt,
          inboxId: 42,
        ),
      ]);
      final ref = await engine.sourceSmsOf((await ledger()).single.id);
      expect(ref?.inboxId, 42);
      expect(ref?.receivedAt, base.receivedAt);
    });

    test('is null for a manual entry', () async {
      final manual = await engine.addManualExpense(
        amount: const Paise(100),
        occurredAt: DateTime.utc(2026, 12, 7),
        label: 'Chai',
      );
      expect(await engine.sourceSmsOf(manual), isNull);
    });
  });
}
