@Tags(['benchmark'])
library;

import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:test/test.dart';

import 'history_archive.dart';
import 'support.dart';

void main() {
  test(
    '10,000 admitted messages backfill within the budget',
    () async {
      final base = loadFixtures().firstWhere(
        (f) => f['name'] == 'hdfc_upi_sent',
      );
      final engine = await FincyEngine.open(
        executor: NativeDatabase.memory(),
        parserBundleJson: bundleJson(),
        merchantsJson: merchantsJson(),
        fingerprintKey: List<int>.generate(32, (i) => i),
      );
      addTearDown(engine.close);
      final archive = FakeArchive([
        for (var i = 1; i <= 10000; i++)
          (id: i, sms: syntheticParsed(base, i, inboxId: i)),
      ]);

      final watch = Stopwatch()..start();
      final last = await engine.backfill(archive).last;
      watch.stop();
      // ignore: avoid_print
      print('backfill of 10000 messages took ${watch.elapsed}');

      expect(last.done, isTrue);
      expect(last.parsed, 10000);
      expect(watch.elapsed, lessThan(const Duration(seconds: 120)));
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );

  test(
    'classifyAll over 10,000 transactions finishes within 2 s',
    () async {
      final engine = await FincyEngine.open(
        executor: NativeDatabase.memory(),
        parserBundleJson: bundleJson(),
        merchantsJson: merchantsJson(),
        fingerprintKey: List<int>.generate(32, (i) => i),
      );
      addTearDown(engine.close);
      final base = loadFixtures().firstWhere(
        (f) => f['name'] == 'hdfc_upi_sent',
      );
      await engine.ingest([
        for (var i = 1; i <= 10000; i++) syntheticParsed(base, i, inboxId: i),
      ]);

      final watch = Stopwatch()..start();
      await engine.reclassify();
      watch.stop();
      // ignore: avoid_print
      print('classifyAll of 10000 transactions took ${watch.elapsed}');

      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
