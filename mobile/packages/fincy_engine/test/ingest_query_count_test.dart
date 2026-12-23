/// One more message costs the same number of queries however many payments of
/// its amount the ledger holds near it. A look-up for each of them once made
/// the first import of a long inbox take twice as long.
library;

import 'package:drift/drift.dart'
    show ApplyInterceptor, QueryExecutor, QueryInterceptor, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:test/test.dart';

import 'support.dart';

final class _Counter extends QueryInterceptor {
  int selects = 0;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    selects++;
    return super.runSelect(executor, statement, args);
  }
}

IncomingSms _sms(int n, String body) => IncomingSms(
  sender: 'VM-HDFCBK',
  body: RawText(body),
  receivedAt: DateTime.utc(2026, 12, 3, 6).add(Duration(minutes: 3 * n)),
  inboxId: n,
);

String _upi(int n) =>
    'Rs 500.00 debited from HDFC Bank A/c XX7781 to VPA kiosk$n@okaxis on '
    '03-12-26. UPI Ref ${700000000000 + n}';

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  for (final (what, last) in [
    ('a UPI payment', _upi(999)),
    (
      'cash by a debit card',
      'Withdrawn Rs.500 From HDFC Bank Card x1190 At SECTOR 12 ATM On '
          '2026-12-03:18:21:09 Bal Rs.8200',
    ),
  ]) {
    test('$what costs the same queries beside 5 payments and 50', () async {
      Future<int> selectsBeside(int payments) async {
        final counter = _Counter();
        final engine = await FincyEngine.open(
          executor: NativeDatabase.memory().interceptWith(counter),
          fullClassifyDelay: Duration.zero,
          parserBundleJson: bundleJson(),
          merchantsJson: merchantsJson(),
          shopWordsJson: shopWordsJson(),
          fingerprintKey: List<int>.generate(32, (i) => i),
        );
        addTearDown(engine.close);
        await engine.ingest([
          for (var n = 1; n <= payments; n++) _sms(n, _upi(n)),
        ]);
        counter.selects = 0;
        // Far enough from the others that only the 6 hour window holds them.
        await engine.ingest([_sms(70, last)]);
        return counter.selects;
      }

      expect(await selectsBeside(50), await selectsBeside(5));
    });
  }
}
