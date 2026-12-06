import 'dart:async';

import 'package:fincy/app/clock.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/ripple.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/entries.dart';

final _now = DateTime.utc(2026, 12, 8, 16, 20);

/// An entry whose time follows its id, a second apart from 16:12 UTC.
LedgerEntry _e({required int id, int paise = 48600, DateTime? at}) => entry(
  id: id,
  paise: paise,
  at: at ?? DateTime.utc(2026, 12, 8, 16, 12).add(Duration(seconds: id)),
);

void main() {
  late StreamController<List<LedgerEntry>> ledger;
  late ProviderContainer container;
  late List<RippleEvent> events;

  setUp(() {
    ledger = StreamController<List<LedgerEntry>>();
    container = ProviderContainer(
      overrides: [
        ledgerProvider.overrideWith((ref) => ledger.stream),
        clockSourceProvider.overrideWithValue(() => _now),
      ],
    );
    events = [];
    container.listen(moneyRippleProvider, (_, next) {
      final v = next.value;
      if (v != null) events.add(v);
    });
  });

  tearDown(() async {
    container.dispose();
    await ledger.close();
  });

  Future<void> emit(List<LedgerEntry> entries) async {
    ledger.add(entries);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
  }

  test('the first emission only records what exists', () async {
    await emit([_e(id: 1), _e(id: 2)]);
    expect(events, isEmpty);
  });

  test('a new entry rings once, with that entry', () async {
    await emit([_e(id: 1)]);
    await emit([_e(id: 2), _e(id: 1)]);
    expect(events, hasLength(1));
    expect(events.single.ids, {2});
    expect(events.single.entries.single.id, 2);

    // The same ledger again is not new.
    await emit([_e(id: 2), _e(id: 1)]);
    expect(events, hasLength(1));
  });

  test('a removed or edited entry does not ring', () async {
    await emit([_e(id: 1), _e(id: 2)]);
    await emit([_e(id: 2)]);
    await emit([_e(id: 2, paise: 100)]);
    expect(events, isEmpty);
  });

  test('a catch-up import (many new entries) does not ring', () async {
    await emit([_e(id: 1)]);
    await emit([for (var i = 0; i <= rippleMaxBatch + 1; i++) _e(id: i + 1)]);
    expect(events, isEmpty);
    // Up to the limit still rings.
    await emit([
      for (var i = 0; i <= rippleMaxBatch + 1; i++) _e(id: i + 1),
      for (var i = 0; i < rippleMaxBatch; i++) _e(id: 100 + i),
    ]);
    expect(events.single.entries, hasLength(rippleMaxBatch));
  });

  test('a ledger error is ignored', () async {
    await emit([_e(id: 1)]);
    ledger.addError(StateError('boom'));
    await Future<void>.delayed(Duration.zero);
    await emit([_e(id: 1), _e(id: 3)]);
    expect(events, hasLength(1));
  });

  test('an empty ledger then a first payment rings', () async {
    await emit(const []);
    await emit([_e(id: 1)]);
    expect(events.single.ids, {1});
  });

  test(
    'a small backfill of old messages does not ring, a fresh one does',
    () async {
      await emit([_e(id: 50)]);
      // Older than the freshness window.
      await emit([_e(id: 51, at: DateTime.utc(2026, 12, 8, 9)), _e(id: 50)]);
      expect(events, isEmpty);
      // Inside the window but older than what was already seen.
      await emit([
        _e(id: 52, at: DateTime.utc(2026, 12, 8, 16, 12, 10)),
        _e(id: 51, at: DateTime.utc(2026, 12, 8, 9)),
        _e(id: 50),
      ]);
      expect(events, isEmpty);
      // A genuinely new one.
      await emit([
        _e(id: 53, at: DateTime.utc(2026, 12, 8, 16, 19)),
        _e(id: 52, at: DateTime.utc(2026, 12, 8, 16, 12, 10)),
        _e(id: 51, at: DateTime.utc(2026, 12, 8, 9)),
        _e(id: 50),
      ]);
      expect(events.single.ids, {53});
      expect(events.single.at, _now);
    },
  );
}
