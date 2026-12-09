import 'package:fincy_engine/fincy_engine.dart';
import 'package:test/test.dart';

import 'history_archive.dart';
import 'support.dart';

/// Which SMS backs a payment, and healing its inbox id when it is re-matched.
void main() {
  late FincyEngine engine;

  setUp(() async => engine = await openTestEngine());
  tearDown(() => engine.close());

  final at = DateTime.utc(2026, 12, 8, 10);
  const body = 'Rs 100.00 debited from A/c XX1111 towards SHOP';

  IncomingSms sms({int? id}) => IncomingSms(
    sender: 'AX-HDFCBK',
    body: RawText(body),
    receivedAt: at,
    inboxId: id,
  );

  Future<int> onlyTxn() async => (await engine.watchLedger().first).single.id;

  Future<Object?> storedInboxId() async =>
      (await engine.database
              .customSelect('SELECT inbox_id FROM source_events')
              .getSingle())
          .data['inbox_id'];

  test('email-only payment has no SMS ref', () async {
    await engine.ingestEmails([
      emailOf(
        body:
            'Rs.499.00 is debited from your HDFC Bank Credit Card ending '
            '1234 towards SWIGGY on 08 Dec, 2026 at 15:30:00.',
        at: at,
      ),
    ]);
    expect(await engine.sourceSmsOf(await onlyTxn()), isNull);
  });

  test(
    'SMS with no inbox id still gives a ref with sender and amount',
    () async {
      await engine.ingest([sms()]);
      final ref = (await engine.sourceSmsOf(await onlyTxn()))!;
      expect(ref.inboxId, isNull);
      expect(ref.receivedAt, at);
      expect(ref.sender, 'AX-HDFCBK');
      expect(ref.amount, const Paise(10000));
    },
  );

  test('a duplicate re-match heals a null inbox id', () async {
    await engine.ingest([sms()]);
    final report = await engine.ingest([sms(id: 7)]);
    expect(report.duplicates, 1);
    expect(await storedInboxId(), 7);
  });

  test('a duplicate re-match heals a different inbox id', () async {
    await engine.ingest([sms(id: 3)]);
    await engine.ingest([sms(id: 9)]);
    expect(await storedInboxId(), 9);
    // The same id again changes nothing.
    await engine.ingest([sms(id: 9)]);
    expect(await storedInboxId(), 9);
  });

  test('a skeleton upgrade on rescan heals the inbox id', () async {
    await engine.ingest([sms()]);
    final db = engine.database;
    await db.customStatement('DELETE FROM txn_events');
    await db.customStatement('DELETE FROM transactions');
    await db.customStatement("UPDATE source_events SET outcome = 'unknown'");
    await engine.rescan(FakeArchive([(id: 5, sms: sms(id: 5))])).drain<void>();
    expect(await storedInboxId(), 5);
    expect((await engine.sourceSmsOf(await onlyTxn()))?.inboxId, 5);
  });

  test('a rescan heals the inbox id of a parsed event', () async {
    await engine.ingest([sms()]);
    await engine.rescan(FakeArchive([(id: 6, sms: sms(id: 6))])).drain<void>();
    expect(await storedInboxId(), 6);
  });

  test('SMS after email merges and the ref resolves to the SMS', () async {
    await engine.ingestEmails([
      emailOf(
        body:
            'Rs.100.00 is debited from your HDFC Bank account ending 1111 '
            'towards SHOP on 08 Dec, 2026.',
        at: at.add(const Duration(minutes: 5)),
      ),
    ]);
    await engine.ingest([sms(id: 11)]);
    final entry = (await engine.watchLedger().first).single;
    expect(entry.channels, {Channel.sms, Channel.email});
    final ref = (await engine.sourceSmsOf(entry.id))!;
    expect(ref.inboxId, 11);
    expect(ref.sender, 'AX-HDFCBK');
  });
}
