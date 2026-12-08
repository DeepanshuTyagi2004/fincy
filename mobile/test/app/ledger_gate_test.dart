import 'dart:async';

import 'package:fincy/app/ledger_gate.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/entries.dart';
import '../support/shell_harness.dart';

/// The settled snapshot (#115): while messages are read the gate holds the
/// last settled ledger, and it reads the ledger again once the read settles.
void main() {
  late List<StreamController<List<LedgerEntry>>> opened;
  late LedgerGate gate;
  late List<List<LedgerEntry>> seen;

  final first = [entry(id: 1, paise: 100)];
  final halfRead = [entry(id: 2, paise: 900), entry(id: 1, paise: 100)];
  final settled = [entry(id: 2, paise: 250), entry(id: 1, paise: 100)];

  StreamController<List<LedgerEntry>> live() => opened.last;

  setUp(() async {
    opened = [];
    seen = [];
    gate = LedgerGate(() {
      final c = StreamController<List<LedgerEntry>>();
      opened.add(c);
      return c.stream;
    });
    gate.watch().listen(seen.add);
  });
  tearDown(() => gate.close());

  Future<void> emit(List<LedgerEntry> entries) async {
    live().add(entries);
    await pumpEventQueue();
  }

  test('holds the settled ledger during a read, then reads it again', () async {
    gate.settle(true);
    await emit(first);
    expect(gate.firstRead, isFalse);

    gate.settle(false);
    await pumpEventQueue();
    expect(live().hasListener, isFalse, reason: 'no half-read ledger arrives');
    expect(gate.firstRead, isFalse);

    gate.settle(true);
    await emit(settled);
    expect(seen, [first, settled]);
  });

  test('first read: no snapshot yet, the live ledger passes', () async {
    gate.settle(false);
    await emit(halfRead);
    expect(gate.firstRead, isTrue);
    expect(seen, [halfRead]);

    gate.settle(true);
    await emit(settled);
    expect(gate.firstRead, isFalse);
    expect(seen, [halfRead, settled]);
  });

  test('an empty settled ledger is nothing to hold', () async {
    gate.settle(true);
    await emit(const []);
    gate.settle(false);
    await emit(halfRead);
    expect(gate.firstRead, isTrue);
    expect(seen.last, halfRead);
  });

  test('the read opened on settle still lands when a read starts', () async {
    gate.settle(true);
    gate.settle(false);
    await emit(first);
    expect(gate.firstRead, isFalse);
    expect(live().hasListener, isFalse);
    expect(seen, [first]);
  });

  test('a new watcher gets the held snapshot without a read', () async {
    gate.settle(true);
    await emit(first);
    gate.settle(false);
    final again = <List<LedgerEntry>>[];
    gate.watch().listen(again.add);
    await pumpEventQueue();
    expect(again, [first]);
    expect(live().hasListener, isFalse);
  });

  test('a ledger error reaches the watcher', () async {
    Object? error;
    gate.watch().listen((_) {}, onError: (Object e) => error = e);
    gate.settle(true);
    live().addError(StateError('db'));
    await pumpEventQueue();
    expect(error, isStateError);
  });

  test('on the real engine the settled ledger reaches the app', () async {
    final engine = await openMemoryEngine();
    addTearDown(engine.close);
    await engine.ingest(sampleMessages);
    final c = ProviderContainer(
      overrides: [engineProvider.overrideWithValue(engine)],
    );
    addTearDown(c.dispose);
    c.listen(firstReadProvider, (_, _) {});
    final ledger = await c.read(ledgerProvider.future);
    expect(ledger, isNotEmpty);
    expect(await c.read(settledProvider.future), isTrue);
    expect(c.read(firstReadProvider), isFalse);
  });

  test('a failed settled read is not retried: totals keep reading', () async {
    final c = ProviderContainer(
      overrides: [
        settledProvider.overrideWith((ref) => Stream.error(StateError('db'))),
      ],
    );
    addTearDown(c.dispose);
    c.listen(settledProvider, (_, _) {});
    await pumpEventQueue();
    expect(c.read(settledProvider).hasError, isTrue);
    expect(c.read(firstReadProvider), isTrue);
  });
}
