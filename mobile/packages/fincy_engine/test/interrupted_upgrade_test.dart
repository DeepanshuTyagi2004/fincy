import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:fincy_engine/src/store/database.dart';
import 'package:test/test.dart';

import 'drift/fincy/generated/schema.dart';

/// Stops the app during the upgrade: at the statement holding [statement], or
/// right after the commit when it is null.
final class _Killed extends QueryInterceptor {
  _Killed([this.statement]);
  final String? statement;

  // drift hands the upgrade its own executor, so wrap that one too.
  @override
  Future<bool> ensureOpen(QueryExecutor executor, QueryExecutorUser user) =>
      super.ensureOpen(executor, _Wrapped(user, this));

  @override
  Future<void> runCustom(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    final at = this.statement;
    if (at != null && statement.contains(at)) throw StateError('killed');
    return super.runCustom(executor, statement, args);
  }

  @override
  Future<void> commitTransaction(TransactionExecutor inner) async {
    await super.commitTransaction(inner);
    if (statement == null) throw StateError('killed');
  }
}

final class _Wrapped implements QueryExecutorUser {
  _Wrapped(this.user, this.interceptor);
  final QueryExecutorUser user;
  final QueryInterceptor interceptor;

  @override
  int get schemaVersion => user.schemaVersion;

  @override
  Future<void> beforeOpen(QueryExecutor executor, OpeningDetails details) =>
      user.beforeOpen(executor.interceptWith(interceptor), details);
}

/// Audit #26: an upgrade the app did not finish must not leave a database
/// that can never be opened again.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  for (final (name, killed) in [
    ('in the middle', _Killed('balance_gap_dismissals')),
    ('just after its last step', _Killed()),
  ]) {
    test('an upgrade stopped $name runs again on the next open', () async {
      final verifier = SchemaVerifier(GeneratedHelper());
      final schema = await verifier.schemaAt(6);
      schema.rawDatabase.execute(
        'INSERT INTO transactions (amount_paise, direction, ledger_class, '
        "occurred_at, bank, method) VALUES (25000, 'debit', 'spend', "
        "1700000000, 'HDFC', 'upi')",
      );
      NativeDatabase open() => NativeDatabase.opened(
        schema.rawDatabase,
        closeUnderlyingOnClose: false,
      );

      final first = FincyDatabase(open().interceptWith(killed));
      await expectLater(
        first.select(first.transactions).get(),
        throwsA(anything),
      );
      await first.close();

      final second = FincyDatabase(open());
      final rows = await second.select(second.transactions).get();
      expect(rows.single.amountPaise, 25000);
      expect(await second.select(second.balanceGapDismissals).get(), isEmpty);
      await second.close();
    });
  }
}
