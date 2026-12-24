import 'dart:io';

import 'package:fincy/widgets/list_row.dart';
import 'package:fincy/features/splits/contact_picker.dart';
import 'package:fincy/app/local_data.dart';
import 'package:fincy/features/splits/pending_people.dart';
import 'package:fincy/platform/contract.g.dart' show FincyHostApi;
import 'package:fincy_engine/fincy_engine.dart' show IncomingSms;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import 'fake_api.dart';
import 'memory_key_store.dart';
import 'shell_harness.dart';
import 'splits_harness.dart' show meId;

/// Pumps the real app at [location] with [api] as the backend ([offline]: the
/// phone has no connection). Reduced motion
/// is on: orbs and rings animate for ever and would stop `pumpAndSettle`.
Future<MemoryKeyStore> openSplits(
  WidgetTester tester,
  FakeApi api, {
  String location = '/splits',
  MemoryKeyStore? keys,
  bool dark = true,
  double textScale = 1,
  Size size = const Size(390, 844),
  List<Override> overrides = const [],
  List<IncomingSms> messages = const [],
  bool offline = false,
  DateTime Function()? clock,
  FincyHostApi? host,
  bool cancelContacts = false,
}) async {
  final engine = await openEngine(tester, messages: messages);
  keys ??= MemoryKeyStore();
  await pumpApp(
    tester,
    engine,
    initialLocation: location,
    keys: keys,
    dark: dark,
    textScale: textScale,
    size: size,
    reducedMotion: true,
    clock: clock,
    host: host,
    api: ApiHarness(
      api,
      session: oldSession,
      // Offline: every request fails to connect.
      http: offline
          ? MockClient((_) async => throw const SocketException('off'))
          : null,
    ).client,
    overrides: [
      ...overrides,
      if (cancelContacts)
        contactPickerProvider.overrideWithValue(() async => null),
    ],
  );
  return keys;
}

/// Picks someone saved as not on Fincy, who is never offered in the People
/// row: through the contacts (open the app with `cancelContacts`).
Future<void> pickSaved(WidgetTester tester, String name) async {
  for (final target in [
    find.byKey(const ValueKey('split-contacts')),
    find.widgetWithText(ListRow, name),
  ]) {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }
}

/// A key store that already holds Kabir (not on Fincy) owing 810.
Future<MemoryKeyStore> keysWithKabir({int owes = 81000}) async {
  final keys = MemoryKeyStore()..values[dataOwnerKeyName] = meId.codeUnits;
  await PendingStore(keys, meId).write(
    PendingState(
      members: const [
        PendingMember(
          id: 'p-kabir',
          name: 'Kabir Shah',
          phone: '+919811111111',
        ),
      ],
      entries: [
        if (owes != 0)
          PendingEntry(
            memberId: 'p-kabir',
            paise: owes,
            note: 'BESCOM electricity',
            at: DateTime.utc(2026, 12, 5),
          ),
      ],
    ),
  );
  return keys;
}

/// The balance row (or the lead card) that reads [sentence]: who owes whom is
/// said to a screen reader, and shown as name, amount and direction.
Finder balanceRow(String sentence) => find.byWidgetPredicate(
  (w) => w is Semantics && w.properties.label == sentence,
  description: 'balance row "$sentence"',
);

/// Opens the overview from the Splits tab.
Future<void> openOverview(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Overview'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Overview'));
  await tester.pumpAndSettle();
}

/// Scrolls to the balance row that reads [sentence] and taps it.
Future<void> tapRow(WidgetTester tester, String sentence) async {
  await tester.ensureVisible(balanceRow(sentence));
  await tester.pumpAndSettle();
  await tester.tap(balanceRow(sentence));
  await tester.pumpAndSettle();
}
