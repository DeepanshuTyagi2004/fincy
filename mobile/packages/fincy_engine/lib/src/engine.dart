import 'package:drift/drift.dart';
import 'package:meta/meta.dart';

import 'budgets/budgets.dart' as budgets_;
import 'classify/merchants.dart';
import 'domain/money.dart';
import 'domain/time.dart';
import 'domain/transaction.dart';
import 'ingest/incoming_sms.dart';
import 'parse/banks.dart';
import 'parse/bundle.dart';
import 'parse/gate_policy.dart';
import 'parse/parser.dart';
import 'pipeline/history.dart';
import 'pipeline/ingest.dart';
import 'ports.dart';
import 'recurring/recurring.dart';
import 'rules/rules.dart' as rules_;
import 'store/database.dart';

/// The `bank` of an entry the user typed in rather than read from a message.
const manualBank = 'Manual';

/// How many messages of each kind one [FincyEngine.ingest] call handled.
final class IngestReport {
  const IngestReport({
    required this.parsed,
    required this.duplicates,
    required this.nonFinancial,
    required this.rejected,
    required this.unknown,
  });

  final int parsed;
  final int duplicates;
  final int nonFinancial;
  final int rejected;
  final int unknown;
}

final class LedgerEntry {
  const LedgerEntry({
    required this.id,
    required this.amount,
    required this.direction,
    required this.ledgerClass,
    required this.occurredAt,
    required this.bank,
    required this.method,
    this.accountLast4,
    this.counterparty,
    this.upiId,
    this.category = rules_.defaultCategory,
  });

  final int id;
  final Paise amount;
  final Direction direction;
  final LedgerClass ledgerClass;
  final DateTime occurredAt;
  final String bank;
  final String? accountLast4;
  final String? counterparty;
  final String? upiId;
  final PaymentMethod method;

  /// From the user's rules; `other` when none matches.
  final String category;
}

/// Totals for one IST calendar month. [spend] is a positive amount.
final class MonthSummary {
  const MonthSummary({
    required this.spend,
    required this.income,
    required this.needsReview,
  });

  final Paise spend;
  final Paise income;
  final int needsReview;
}

/// The one entry point the app uses: SMS in, ledger out.
final class FincyEngine {
  FincyEngine._(
    this._db,
    this._parser,
    this._gatePolicy,
    this._banks,
    this._merchants,
    this._key,
  );

  final FincyDatabase _db;
  final Parser _parser;
  final GatePolicy _gatePolicy;
  final List<BankInfo> _banks;
  final MerchantDirectory _merchants;
  final List<int> _key;

  static Future<FincyEngine> open({
    required QueryExecutor executor,
    required String parserBundleJson,
    required String merchantsJson,
    required List<int> fingerprintKey,
  }) async {
    if (fingerprintKey.length != 32) {
      throw ArgumentError.value(
        fingerprintKey.length,
        'fingerprintKey',
        'must be 32 bytes',
      );
    }
    // Parse first: bad data must throw before the executor is used.
    final bundle = ParserBundle.fromJson(parserBundleJson);
    final merchants = MerchantDirectory.fromJson(merchantsJson);
    return FincyEngine._(
      FincyDatabase(executor),
      Parser(bundle),
      GatePolicy.fromBundle(bundle),
      List.unmodifiable(bundle.banks),
      merchants,
      List.unmodifiable(fingerprintKey),
    );
  }

  /// Every institution whose SMS the app can read.
  List<BankInfo> get supportedBanks => _banks;

  /// Which messages are worth reading at all; see [GatePolicy].
  GatePolicy get gatePolicy => _gatePolicy;

  /// The brand directory; later classification steps read it.
  @internal
  MerchantDirectory get merchants => _merchants;

  @visibleForTesting
  FincyDatabase get database => _db;

  Future<IngestReport> ingest(List<IncomingSms> messages) async {
    final counts = <IngestResult, int>{};
    for (final sms in messages) {
      final result = await ingestOne(_db, _parser, _key, sms);
      counts.update(result, (n) => n + 1, ifAbsent: () => 1);
    }
    return IngestReport(
      parsed: counts[IngestResult.parsed] ?? 0,
      duplicates: counts[IngestResult.duplicate] ?? 0,
      nonFinancial: counts[IngestResult.nonFinancial] ?? 0,
      rejected: counts[IngestResult.rejected] ?? 0,
      unknown: counts[IngestResult.unknown] ?? 0,
    );
  }

  /// Imports the inbox newest to oldest, resuming from the stored cursor.
  Stream<ImportProgress> backfill(SmsArchive archive, {int pageLimit = 200}) =>
      _singleFlight(() => runBackfill(_db, _parser, _key, archive, pageLimit));

  /// Imports messages newer than the last import; runs [backfill] first if it
  /// has not finished.
  Stream<ImportProgress> catchUp(SmsArchive archive, {int pageLimit = 200}) =>
      _singleFlight(() => runCatchUp(_db, _parser, _key, archive, pageLimit));

  bool _historyRunning = false;

  /// At most one history run per engine. The flag is taken when the stream is
  /// listened to and cleared on completion, error and cancellation.
  Stream<ImportProgress> _singleFlight(
    Stream<ImportProgress> Function() start,
  ) async* {
    if (_historyRunning) throw StateError('history import already running');
    _historyRunning = true;
    try {
      yield* start();
    } finally {
      _historyRunning = false;
    }
  }

  /// How many sender codes sent money messages the app could not read.
  Future<int> unreadSenderCount() => _db.unreadSenderCount();

  /// Ids of the banks that have messages in the inbox.
  Future<Set<String>> seenBankIds() async => {
    for (final sender in await _db.distinctSenders())
      ?_parser.bankForSender(sender)?.id,
  };

  Future<ImportState> importState() => readImportState(_db);

  /// Every transaction, newest first. Emits again whenever the ledger changes.
  Stream<List<LedgerEntry>> watchLedger() {
    final query = _db.select(_db.transactions)
      ..orderBy([
        (t) => OrderingTerm.desc(t.occurredAt),
        (t) => OrderingTerm.desc(t.id),
      ]);
    // Ledger rows and user rules both decide an entry, so watch both tables.
    return _db
        .customSelect(
          'SELECT 1',
          readsFrom: {_db.transactions, _db.categoryRules},
        )
        .watch()
        .asyncMap((_) async {
          final resolver = await rules_.loadResolver(_db);
          final rows = await query.get();
          return rows.map((r) => _entryOf(r, resolver)).toList();
        });
  }

  Future<List<budgets_.Budget>> budgets() => budgets_.listBudgets(_db);

  /// Sets the overall limit ([category] null) or one category's limit. A
  /// [monthlyPaise] of 0 removes it.
  Future<void> setBudget({String? category, required int monthlyPaise}) =>
      budgets_.setBudget(_db, category: category, monthlyPaise: monthlyPaise);

  /// Spend against every budget in the IST month.
  Future<List<budgets_.BudgetUsage>> budgetUsage(int year, int month) =>
      budgets_.budgetUsage(_db, year, month);

  Future<List<RecurringPayment>> recurring() => detectRecurring(_db);

  Future<List<rules_.CategoryRule>> rules() => rules_.listRules(_db);

  /// Always map [pattern] (payee name or UPI id) to [category].
  Future<void> upsertRule(String pattern, String category) =>
      rules_.upsertRule(_db, pattern, category);

  Future<void> removeRule(String pattern) => rules_.removeRule(_db, pattern);

  /// Records an expense the user typed in, and returns its ledger id.
  ///
  /// [label] is what the entry is called in the ledger (stored as its payee).
  /// A [category] other than the default is kept by a rule on [label], so the
  /// entry resolves to it like any other; a rule the user already made for
  /// that label wins. Throws [ArgumentError] unless [amount] is positive.
  Future<int> addManualExpense({
    required Paise amount,
    required DateTime occurredAt,
    required String label,
    String category = rules_.defaultCategory,
  }) {
    if (amount.value <= 0) {
      throw ArgumentError.value(amount.value, 'amount', 'must be positive');
    }
    return _db.transaction(() async {
      if (category != rules_.defaultCategory) {
        await _db
            .into(_db.categoryRules)
            .insert(
              CategoryRulesCompanion.insert(
                pattern: rules_.normalizeRulePattern(label),
                category: category.trim().toLowerCase(),
                source: 'manual',
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }
      return _db
          .into(_db.transactions)
          .insert(
            TransactionsCompanion.insert(
              amountPaise: amount.value,
              direction: Direction.debit.name,
              ledgerClass: LedgerClass.spend.name,
              occurredAt: occurredAt.toUtc(),
              bank: manualBank,
              method: PaymentMethod.other.name,
              counterparty: Value(label.trim()),
            ),
          );
    });
  }

  Future<MonthSummary> monthSummary(int year, int month) async {
    if (month < 1 || month > 12) {
      throw ArgumentError.value(month, 'month', 'must be 1..12');
    }
    final range = istMonthRangeUtc(year, month);
    final rows =
        await (_db.select(_db.transactions)..where(
              (t) =>
                  t.occurredAt.isBiggerOrEqualValue(range.fromUtc) &
                  t.occurredAt.isSmallerThanValue(range.toUtc),
            ))
            .get();
    var spend = const Paise(0);
    var income = const Paise(0);
    var needsReview = 0;
    for (final row in rows) {
      final amount = Paise(row.amountPaise);
      final ledgerClass = LedgerClass.values.byName(row.ledgerClass);
      if (ledgerClass == LedgerClass.spend) spend += amount;
      if (ledgerClass == LedgerClass.income) income += amount;
      if (ledgerClass == LedgerClass.needsReview) needsReview++;
    }
    return MonthSummary(spend: spend, income: income, needsReview: needsReview);
  }

  /// Deletes every row of every table: the ledger, the budgets and the rules.
  /// Used once the account is deleted on the server.
  Future<void> wipe() => _db.transaction(() async {
    for (final table in _db.allTables) {
      await _db.delete(table).go();
    }
  });

  Future<void> close() => _db.close();
}

LedgerEntry _entryOf(TxnRow row, rules_.RuleResolver resolver) => LedgerEntry(
  id: row.id,
  amount: Paise(row.amountPaise),
  direction: Direction.values.byName(row.direction),
  ledgerClass: LedgerClass.values.byName(row.ledgerClass),
  // Drift reads DateTime columns back in local time.
  occurredAt: row.occurredAt.toUtc(),
  bank: row.bank,
  accountLast4: row.accountLast4,
  counterparty: row.counterparty,
  upiId: row.upiId,
  method: PaymentMethod.values.byName(row.method),
  category: resolver.categoryOf(
    upiId: row.upiId,
    counterparty: row.counterparty,
  ),
);
