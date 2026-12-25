import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/store/database.dart'
    show PatternCandidatesCompanion, TransactionsCompanion;
import 'package:test/test.dart';

import 'support.dart';

void main() {
  final key = List<int>.generate(32, (i) => i);
  final fixtures = loadFixtures();

  Map<String, Object?> fixture(String name) =>
      fixtures.firstWhere((f) => f['name'] == name);

  IncomingSms smsOf(
    String name, {
    String? sender,
    String? body,
    DateTime? receivedAt,
  }) => smsFromFixture(
    fixture(name),
    sender: sender,
    body: body,
    receivedAt: receivedAt,
  );

  List<IncomingSms> allMessages() => [
    for (final f in fixtures) smsFromFixture(f),
  ];

  late FincyEngine engine;

  setUp(() async {
    engine = await FincyEngine.open(
      executor: NativeDatabase.memory(),
      parserBundleJson: bundleJson(),
      merchantsJson: merchantsJson(),
      shopWordsJson: shopWordsJson(),
      fingerprintKey: key,
    );
  });

  tearDown(() => engine.close());

  Future<List<LedgerEntry>> ledger() => engine.watchLedger().first;

  Future<int> countRows(String table) async {
    final row = await engine.database
        .customSelect('SELECT COUNT(*) AS n FROM $table')
        .getSingle();
    return row.read<int>('n');
  }

  test('ingesting every fixture reports each outcome', () async {
    final report = await engine.ingest(allMessages());
    expect(report.parsed, 85);
    expect(report.duplicates, 0);
    expect(report.nonFinancial, 38);
    expect(report.rejected, 2);
    expect(report.unknown, 7);

    final entries = await ledger();
    // 85 parsed; the Canara companion credit merges into its detailed twin.
    expect(entries, hasLength(81));
    final times = entries.map((e) => e.occurredAt).toList();
    expect(times, [...times]..sort((a, b) => b.compareTo(a)));
    expect(times.every((t) => t.isUtc), isTrue);
    final upi = entries.firstWhere((e) => e.amount.value == 10000000);
    expect(upi.bank, 'HDFC');
    expect(entries.map((e) => e.amount.value), contains(49900));
  });

  test('non-financial messages leave no event row, only a count', () async {
    await engine.ingest(allMessages());
    expect(await countRows('source_events'), 94);
    final stats = await engine.database
        .customSelect('SELECT kind, count FROM ingest_stats')
        .get();
    final total = stats.fold<int>(0, (sum, r) => sum + r.read<int>('count'));
    // 38 non-financial messages, and the one unlisted sender whose money text
    // was read.
    expect(total, 39);
    final otp = stats.firstWhere((r) => r.read<String>('kind') == 'otp');
    expect(otp.read<int>('count'), 1);
  });

  test('re-ingesting the same batch only counts duplicates', () async {
    await engine.ingest(allMessages());
    final report = await engine.ingest(allMessages());
    expect(report.duplicates, 94);
    expect(report.nonFinancial, 38);
    expect(report.parsed, 0);
    expect((await ledger()), hasLength(81));
  });

  test('same inbox id and date is a duplicate even if the text differs, a '
      'reused id with a new date is a new message', () async {
    final first = IncomingSms(
      sender: 'AD-HDFCBK',
      body: smsOf('hdfc_upi_credit').body,
      receivedAt: DateTime.utc(2026, 12, 5, 11),
      inboxId: 7,
    );
    final second = IncomingSms(
      sender: 'AD-HDFCBK',
      body: smsOf('hdfc_card_spent').body,
      receivedAt: DateTime.utc(2026, 12, 5, 11),
      inboxId: 7,
    );
    final reused = IncomingSms(
      sender: 'AD-HDFCBK',
      body: smsOf('hdfc_card_spent').body,
      receivedAt: DateTime.utc(2026, 12, 6, 11),
      inboxId: 7,
    );
    await engine.ingest([first]);
    final report = await engine.ingest([second]);
    expect(report.duplicates, 1);
    expect(await ledger(), hasLength(1));
    expect((await engine.ingest([reused])).duplicates, 0);
    expect(await ledger(), hasLength(2));
  });

  test(
    'same text up to 120 s apart is a duplicate, after that a new charge',
    () async {
      await engine.ingest([smsOf('hdfc_card_spent')]);
      final at = DateTime.parse(
        fixture('hdfc_card_spent')['receivedAt'] as String,
      );

      final near = await engine.ingest([
        smsOf(
          'hdfc_card_spent',
          receivedAt: at.add(const Duration(seconds: 120)),
        ),
      ]);
      expect(near.duplicates, 1);
      expect(await ledger(), hasLength(1));

      final far = await engine.ingest([
        smsOf(
          'hdfc_card_spent',
          receivedAt: at.add(const Duration(seconds: 121)),
        ),
      ]);
      expect(far.parsed, 1);
      expect(await ledger(), hasLength(2));
    },
  );

  test('the same alert from another sender prefix is a duplicate', () async {
    await engine.ingest([smsOf('hdfc_card_spent')]);
    final at = DateTime.parse(
      fixture('hdfc_card_spent')['receivedAt'] as String,
    );
    final report = await engine.ingest([
      smsOf(
        'hdfc_card_spent',
        sender: 'VM-HDFCBK',
        receivedAt: at.add(const Duration(seconds: 5)),
      ),
    ]);
    expect(report.duplicates, 1);
    final entries = await ledger();
    expect(entries, hasLength(1));
    expect(entries.single.counterparty, 'NETFLIX');
  });

  test(
    'a prefixed sender repeats within the window, then links later',
    () async {
      await engine.ingest(allMessages());
      final at = DateTime.parse(
        fixture('sbi_upi_debit')['receivedAt'] as String,
      );
      final soon = await engine.ingest([
        smsOf(
          'sbi_upi_debit',
          sender: 'BX-SBIUPI',
          receivedAt: at.add(const Duration(seconds: 5)),
        ),
      ]);
      expect(soon.duplicates, 1);

      final later = await engine.ingest([
        smsOf(
          'sbi_upi_debit',
          sender: 'BX-SBIUPI',
          receivedAt: at.add(const Duration(seconds: 300)),
        ),
      ]);
      expect(later.parsed, 1);
      expect(await ledger(), hasLength(81));
      final links = await engine.database
          .customSelect(
            'SELECT COUNT(*) AS n FROM txn_events te '
            'JOIN transactions t ON t.id = te.txn_id '
            "WHERE t.reference = '634511122233'",
          )
          .getSingle();
      expect(links.read<int>('n'), 3);
    },
  );

  test('month summary totals spend, income and review rows', () async {
    await engine.ingest(allMessages());
    final summary = await engine.monthSummary(2026, 12);
    // The repeated HDFC and SBI fixtures merge into one payment each.
    // Less the unlisted sender's ₹75 debit and Kotak's generic ₹300 debit
    // with no payee or reference (#166), which wait in review.
    expect(summary.spend, const Paise(3313500));
    // Includes the 5 HDFC NEFT/IMPS/RTGS credits (₹93,089 each). Without the 7
    // card-bill payment credits (₹20,726.29), which are transfers.
    expect(summary.income, const Paise(61729432));
    expect(summary.needsReview, 2);
    expect(summary.unsure, greaterThanOrEqualTo(1));
    // One rule: the count is the number of December rows the list calls unsure.
    final december = [
      for (final e in await ledger())
        if (e.occurredAt.isAfter(DateTime.utc(2026, 11, 30, 18, 30)) &&
            e.occurredAt.isBefore(DateTime.utc(2026, 12, 31, 18, 30)))
          e,
    ];
    expect(summary.unsure, december.where((e) => e.showsUnsure).length);
    // Same for the "to review" count and the needs-review list.
    expect(
      summary.needsReview,
      december.where((e) => e.showsNeedsReview).length,
    );
  });

  test(
    'the IST month boundary decides which month a charge falls in',
    () async {
      final changed = IncomingSms(
        sender: 'AD-HDFCBK',
        body: RawText(
          (fixture('hdfc_upi_sent')['body'] as String).replaceAll(
            '634512345678',
            '634500000001',
          ),
        ),
        receivedAt: DateTime.utc(2026, 11, 30, 19),
      );
      await engine.ingest([changed]);
      final december = await engine.monthSummary(2026, 12);
      final november = await engine.monthSummary(2026, 11);
      expect(december.spend, const Paise(25000));
      expect(november.spend, const Paise(0));
    },
  );

  test(
    'a transaction with unknown direction counts as needing review',
    () async {
      final db = engine.database;
      await db
          .into(db.transactions)
          .insert(
            TransactionsCompanion.insert(
              amountPaise: 100,
              direction: Direction.unknown.name,
              ledgerClass: LedgerClass.needsReview.name,
              occurredAt: DateTime.utc(2026, 12, 5),
              bank: 'HDFC',
              method: PaymentMethod.other.name,
            ),
          );
      final summary = await engine.monthSummary(2026, 12);
      expect(summary.needsReview, 1);
      expect(summary.spend, const Paise(0));
    },
  );

  test('watchLedger emits again after a later ingest', () async {
    final emissions = <int>[];
    final sub = engine.watchLedger().listen((l) => emissions.add(l.length));
    await engine.ingest([smsOf('hdfc_card_spent')]);
    await pumpEventQueue();
    await engine.ingest([smsOf('hdfc_upi_credit')]);
    await pumpEventQueue();
    await sub.cancel();
    expect(emissions.last, 2);
    expect(emissions, contains(1));
  });

  test('a rejected event keeps its parser stamp and has no facts', () async {
    await engine.ingest([smsOf('hdfc_bad_amount')]);
    final row = await engine.database
        .customSelect(
          'SELECT outcome, reason, template_id, template_rev, bundle_version,'
          ' amount_paise FROM source_events',
        )
        .getSingle();
    expect(row.read<String>('outcome'), 'rejected');
    expect(row.read<String>('template_id'), 'hdfc_upi_sent');
    expect(row.read<int>('bundle_version'), 14);
    expect(row.read<int?>('amount_paise'), isNull);
  });

  test('open rejects a fingerprint key that is not 32 bytes', () {
    expect(
      FincyEngine.open(
        executor: NativeDatabase.memory(),
        parserBundleJson: bundleJson(),
        merchantsJson: merchantsJson(),
        shopWordsJson: shopWordsJson(),
        fingerprintKey: List<int>.filled(16, 1),
      ),
      throwsArgumentError,
    );
  });

  test('open exposes the merchant directory and rejects a bad one', () async {
    expect(
      engine.merchants.match(counterparty: 'ZOMATO LIMITED')?.id,
      'zomato',
    );
    await expectLater(
      FincyEngine.open(
        executor: NativeDatabase.memory(),
        parserBundleJson: bundleJson(),
        merchantsJson: 'not json',
        shopWordsJson: shopWordsJson(),
        fingerprintKey: key,
      ),
      throwsFormatException,
    );
  });

  test('monthSummary rejects a month outside 1..12', () {
    expect(engine.monthSummary(2026, 0), throwsArgumentError);
    expect(engine.monthSummary(2026, 13), throwsArgumentError);
  });

  test('open rejects a bad parser bundle with FormatException', () {
    expect(
      FincyEngine.open(
        executor: NativeDatabase.memory(),
        parserBundleJson: 'not json',
        merchantsJson: merchantsJson(),
        shopWordsJson: shopWordsJson(),
        fingerprintKey: key,
      ),
      throwsFormatException,
    );
  });

  group('pattern lifecycle', () {
    // Twelve weekday payments to twelve different people between 08:30 and
    // 08:41 IST, 5 to 8 weeks back: a rides candidate. [round] shifts the
    // payee names, so a second call adds evidence with the same rule.
    Future<List<int>> seedRides({
      int round = 0,
      int count = 12,
      int? amount,
    }) async {
      final today = DateTime.now().toUtc();
      final monday = DateTime.utc(
        today.year,
        today.month,
        today.day,
      ).subtract(Duration(days: today.weekday - 1 + 35));
      final ids = <int>[];
      for (var i = 0; i < count; i++) {
        ids.add(
          await engine.database
              .into(engine.database.transactions)
              .insert(
                TransactionsCompanion.insert(
                  amountPaise: amount ?? 8000 + i * 1000,
                  direction: 'debit',
                  ledgerClass: 'spend',
                  occurredAt: monday
                      .subtract(Duration(days: 7 * (i % 4)))
                      .add(Duration(days: i % 5, hours: 3, minutes: i)),
                  bank: 'HDFC',
                  method: 'upi',
                  counterparty: Value('Person ${round}x$i'),
                ),
              ),
        );
      }
      await engine.reclassify();
      return ids;
    }

    // Lunchtime payments (13:00 IST) to one canteen, 5 to 8 weeks back.
    Future<void> seedCanteen({required int count, required int amount}) async {
      final today = DateTime.now().toUtc();
      final monday = DateTime.utc(
        today.year,
        today.month,
        today.day,
      ).subtract(Duration(days: today.weekday - 1 + 35));
      for (var i = 0; i < count; i++) {
        await engine.database
            .into(engine.database.transactions)
            .insert(
              TransactionsCompanion.insert(
                amountPaise: amount,
                direction: 'debit',
                ledgerClass: 'spend',
                occurredAt: monday
                    .subtract(Duration(days: 7 * (i % 4)))
                    .add(Duration(days: i % 5, hours: 7, minutes: 30 + i % 3)),
                bank: 'HDFC',
                method: 'upi',
                counterparty: const Value('Canteen'),
              ),
            );
      }
      await engine.reclassify();
    }

    Future<PatternCandidate> canteen() async =>
        (await engine.watchPatterns().first).singleWhere(
          (c) => c.kind == PatternKind.regularPayee,
        );

    Future<PatternCandidate> rides() async =>
        (await engine.watchPatterns().first).singleWhere(
          (c) => c.kind == PatternKind.rides,
        );

    test('confirming a rides pattern categorises matching payments as '
        'transport', () async {
      final ids = await seedRides();
      final candidate = await rides();
      expect(candidate.status, PatternStatus.suggested);
      expect(candidate.facts['count'], 12);
      // The stored candidate keeps the payments it counted, not as a fact.
      expect(candidate.txnIds.toSet(), ids.toSet());
      expect(candidate.facts, isNot(contains('txnIds')));

      await engine.confirmPattern(candidate.id);

      final confirmed = await rides();
      expect(confirmed.status, PatternStatus.confirmed);
      final entries = {for (final e in await ledger()) e.id: e};
      for (final id in ids) {
        expect(entries[id]!.category, 'transport');
        expect(entries[id]!.categorySource, CategorySource.pattern);
        expect(entries[id]!.patternId, candidate.id);
      }
    });

    test('confirming takes the category the user chose, trimmed', () async {
      final ids = await seedRides();
      await engine.confirmPattern((await rides()).id, category: ' Commute ');
      expect((await rides()).category, 'commute');
      expect(
        (await ledger()).firstWhere((e) => e.id == ids.first).category,
        'commute',
      );
    });

    test('confirming with a pick keeps only the main category', () async {
      final ids = await seedRides();
      await engine.confirmPattern(
        (await rides()).id,
        category: 'transport/auto',
      );
      expect((await rides()).category, 'transport');
      final entry = (await ledger()).firstWhere((e) => e.id == ids.first);
      expect(entry.pick, 'transport');
    });

    test('a confirmed pattern never overrides a per-payment fix', () async {
      final ids = await seedRides();
      await engine.confirmPattern((await rides()).id);
      await engine.setCategory(ids.first, 'food');

      final entries = {for (final e in await ledger()) e.id: e};
      expect(entries[ids.first]!.category, 'food');
      expect(entries[ids.first]!.categorySource, CategorySource.userTxn);
      expect(entries[ids.last]!.category, 'transport');
    });

    test('turning a pattern off stops it and keeps it listed', () async {
      final ids = await seedRides();
      await engine.confirmPattern((await rides()).id);
      await engine.turnOffPattern((await rides()).id);

      expect((await rides()).status, PatternStatus.off);
      final entry = (await ledger()).firstWhere((e) => e.id == ids.first);
      expect(entry.category, isNot('transport'));
      expect(entry.patternId, isNull);
    });

    test(
      'a dismissed pattern stays hidden until its evidence doubles',
      () async {
        await seedRides();
        await engine.dismissPattern((await rides()).id);
        expect(
          (await engine.watchPatterns().first).where(
            (c) => c.kind == PatternKind.rides,
          ),
          isEmpty,
        );

        await seedRides(round: 1, count: 11);
        expect(
          (await engine.watchPatterns().first).where(
            (c) => c.kind == PatternKind.rides,
          ),
          isEmpty,
        );

        await seedRides(round: 2, count: 1);
        final back = await rides();
        expect(back.status, PatternStatus.suggested);
        expect(back.evidence, 24);
      },
    );

    test('a confirmed pattern that drifts keeps sorting the older '
        'payments', () async {
      await seedCanteen(count: 10, amount: 8000);
      final before = await canteen();
      await engine.confirmPattern(before.id, category: 'office');
      final old = [for (final e in await ledger()) e.id];

      // Dearer later payments move the detected band.
      await seedCanteen(count: 40, amount: 40000);

      final after = await canteen();
      expect(after.id, isNot(before.id));
      expect(after.status, PatternStatus.confirmed);
      final entries = await ledger();
      for (final e in entries) {
        expect(e.category, 'office', reason: '${e.amount}');
        expect(e.patternId, after.id);
      }
      expect(entries.map((e) => e.id), containsAll(old));

      // The rule is no wider than the two bands together.
      await seedCanteen(count: 1, amount: 90000);
      final outside = (await ledger()).singleWhere(
        (e) => e.amount.value == 90000,
      );
      expect(outside.patternId, isNull);
    });

    test('an answered pattern no longer detected counts the payments that '
        'are left', () async {
      final ids = await seedRides();
      await engine.confirmPattern((await rides()).id);

      // Below the eight payments a rides pattern needs.
      for (final id in ids.take(5)) {
        await engine.deleteManualEntry(id);
      }
      final left = await rides();
      expect(left.status, PatternStatus.confirmed);
      expect(left.txnIds, unorderedEquals(ids.skip(5)));
      expect(left.evidence, 7);
      expect(left.facts['count'], 7);
      expect(left.facts['minPaise'], 13000);
      expect(left.facts['maxPaise'], 19000);
      expect(left.facts['medianPaise'], 16000);

      // A payment the pattern sorts later is one of its payments too.
      final sorted = (await seedRides(round: 1, count: 1, amount: 9000)).single;
      expect((await rides()).txnIds, unorderedEquals([...ids.skip(5), sorted]));
    });

    test('an answered pattern with no payments left keeps its answer and '
        'counts none', () async {
      final ids = await seedRides();
      await engine.confirmPattern((await rides()).id);
      await engine.turnOffPattern((await rides()).id);
      for (final id in ids) {
        await engine.deleteManualEntry(id);
      }

      final empty = await rides();
      expect(empty.status, PatternStatus.off);
      expect(empty.txnIds, isEmpty);
      expect(empty.evidence, 0);
      expect(empty.facts['count'], 0);
    });

    test('watchPatterns emits again when a pattern changes', () async {
      await seedRides();
      final seen = <PatternStatus>[];
      final sub = engine.watchPatterns().listen(
        (list) => seen.add(
          list.singleWhere((c) => c.kind == PatternKind.rides).status,
        ),
      );
      await pumpEventQueue();
      await engine.confirmPattern((await rides()).id);
      await pumpEventQueue();
      await sub.cancel();
      expect(seen.first, PatternStatus.suggested);
      expect(seen.last, PatternStatus.confirmed);
    });

    test('an unknown id, or a missing category, is rejected', () async {
      expect(engine.confirmPattern('nope'), throwsArgumentError);
      expect(engine.dismissPattern('nope'), throwsArgumentError);
      expect(engine.turnOffPattern('nope'), throwsArgumentError);

      await seedRides();
      final id = (await rides()).id;
      await engine.database.customStatement(
        'UPDATE pattern_candidates SET category = NULL WHERE id = ?',
        [id],
      );
      expect(engine.confirmPattern(id), throwsArgumentError);
      expect(engine.confirmPattern(id, category: '  '), throwsArgumentError);
      await engine.confirmPattern(id, category: 'transport');
      expect((await rides()).status, PatternStatus.confirmed);
    });

    test('an insight has no rule to confirm', () async {
      await engine.database
          .into(engine.database.patternCandidates)
          .insert(
            PatternCandidatesCompanion.insert(
              id: 'insight1',
              kind: PatternKind.dayParts.name,
              status: PatternStatus.insight.name,
              evidence: 10,
              factsJson: '{"count":10}',
              updatedAt: DateTime.now().toUtc(),
            ),
          );
      final insight = (await engine.watchPatterns().first).single;
      expect(insight.rule, isNull);
      expect(insight.facts, {'count': 10});
      expect(
        engine.confirmPattern('insight1', category: 'food'),
        throwsStateError,
      );
      expect(engine.dismissPattern('insight1'), throwsStateError);
      expect(engine.turnOffPattern('insight1'), throwsStateError);
    });

    test('only valid transitions are allowed', () async {
      await seedRides();
      final id = (await rides()).id;
      expect(engine.turnOffPattern(id), throwsStateError); // suggested
      await engine.confirmPattern(id);
      expect(engine.confirmPattern(id), throwsStateError);
      expect(engine.dismissPattern(id), throwsStateError);
      await engine.turnOffPattern(id);
      expect(engine.turnOffPattern(id), throwsStateError);
      expect(engine.confirmPattern(id), throwsStateError);
      expect((await rides()).status, PatternStatus.off);
    });

    test('a dismissed pattern cannot be confirmed or turned off', () async {
      await seedRides();
      final id = (await rides()).id;
      await engine.dismissPattern(id);
      expect(engine.confirmPattern(id), throwsStateError);
      expect(engine.turnOffPattern(id), throwsStateError);
      expect(engine.dismissPattern(id), throwsStateError);
    });

    test('a status is never overwritten by a concurrent classifyAll', () async {
      await seedRides();
      final id = (await rides()).id;
      await Future.wait([
        engine.reclassify(),
        engine.confirmPattern(id),
        engine.reclassify(),
      ]);
      expect((await rides()).status, PatternStatus.confirmed);
      await Future.wait([
        engine.reclassify(),
        engine.turnOffPattern(id),
        engine.reclassify(),
      ]);
      await engine.reclassify();
      expect((await rides()).status, PatternStatus.off);
    });

    test('a dismissal survives a concurrent classifyAll', () async {
      await seedRides();
      final id = (await rides()).id;
      await Future.wait([engine.reclassify(), engine.dismissPattern(id)]);
      await engine.reclassify();
      expect(
        (await engine.watchPatterns().first).where(
          (c) => c.kind == PatternKind.rides,
        ),
        isEmpty,
      );
    });

    test(
      'a confirmed rides pattern keeps its answer when its band moves',
      () async {
        final ids = await seedRides();
        final before = await rides();
        await engine.confirmPattern(before.id, category: 'commute');

        await seedRides(round: 1, count: 1, amount: 23000);

        final after = await rides();
        expect(after.id, isNot(before.id));
        expect(after.status, PatternStatus.confirmed);
        expect(after.category, 'commute');
        expect(after.evidence, 13);
        final rows = await engine.database
            .customSelect(
              "SELECT id FROM pattern_candidates WHERE kind = 'rides'",
            )
            .get();
        expect(rows, hasLength(1));
        final entry = (await ledger()).firstWhere((e) => e.id == ids.first);
        expect(entry.category, 'commute');
        expect(entry.patternId, after.id);
      },
    );

    test(
      'a dismissed regular payee stays dismissed when its band moves',
      () async {
        await seedCanteen(count: 20, amount: 3800);
        final before = await canteen();
        await engine.dismissPattern(before.id);

        await seedCanteen(count: 10, amount: 5500);

        expect(
          (await engine.watchPatterns().first).where(
            (c) => c.kind == PatternKind.regularPayee,
          ),
          isEmpty,
        );
        final rows = await engine.database
            .customSelect(
              "SELECT id, status FROM pattern_candidates "
              "WHERE kind = 'regularPayee'",
            )
            .get();
        expect(rows, hasLength(1));
        expect(rows.single.read<String>('id'), isNot(before.id));
        expect(rows.single.read<String>('status'), 'dismissed');
      },
    );

    test('a moved dismissal that expired comes back as a suggestion', () async {
      await seedCanteen(count: 20, amount: 3800);
      await engine.dismissPattern((await canteen()).id);
      await engine.database
          .customStatement('UPDATE pattern_candidates SET dismissed_at = ?', [
            DateTime.now()
                    .toUtc()
                    .subtract(const Duration(days: 61))
                    .millisecondsSinceEpoch ~/
                1000,
          ]);
      await seedCanteen(count: 10, amount: 5500);
      final back = await canteen();
      expect(back.status, PatternStatus.suggested);
    });
  });

  test('a generic card-bill receipt is a transfer, not income (#70)', () async {
    IncomingSms receipt(String body) => IncomingSms(
      sender: 'AD-ICICIB',
      body: RawText(body),
      receivedAt: DateTime.utc(2026, 12, 7, 10),
    );
    // Synthetic wording that no template fits.
    await engine.ingest([
      receipt(
        'Payment of Rs 2,000.00 has been received on your ICICI Bank Credit '
        'Card XX1234 through UPI. UPI Ref no 400000000001.',
      ),
      receipt(
        'We have received a payment of Rs 3,000.00 for A/c. It is credited to '
        'your card ending 1234. Ref no 400000000002.',
      ),
      receipt(
        'Payment of Rs 4,000.00 towards your Credit Card XX1234 has been '
        'received. Ref no 400000000003.',
      ),
    ]);
    expect([
      for (final e in await ledger()) e.ledgerClass,
    ], everyElement(LedgerClass.transfer));
    expect(await ledger(), hasLength(3));
  });

  test('a refund to a card is not read as a bill receipt (#70)', () async {
    await engine.ingest([
      IncomingSms(
        sender: 'AD-ICICIB',
        body: RawText(
          'Refund of payment Rs 700.00 credited to your ICICI Bank Credit Card '
          'XX1234. Ref no 400000000004.',
        ),
        receivedAt: DateTime.utc(2026, 12, 7, 10),
      ),
    ]);
    expect((await ledger()).single.ledgerClass, LedgerClass.income);
  });
}
