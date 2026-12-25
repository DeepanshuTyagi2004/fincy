import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show QueryExecutor, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:fincy/app/api/api_providers.dart';
import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/api/api_client.dart';
import 'package:fincy/app/app.dart';
import 'package:fincy/app/clock.dart';
import 'package:fincy/app/gmail/gmail_providers.dart';
import 'package:fincy/app/import_controller.dart';
import 'package:fincy/app/import_lifecycle.dart';
import 'package:fincy/app/key_store.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/router.dart';
import 'package:fincy/platform/contract.g.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'fake_api.dart';
import 'fake_host_api.dart';
import 'gmail_fakes.dart';
import 'memory_key_store.dart';

List<Map<String, Object?>> _fixtures() =>
    (jsonDecode(
              File(
                'packages/fincy_engine/test/fixtures/sms.json',
              ).readAsStringSync(),
            )
            as List<Object?>)
        .cast<Map<String, Object?>>();

/// A synthetic message from `sms.json`, received at [receivedAt] when given.
///
/// [rename] replaces payee names in the body, to make a payment to a shop the
/// merchant directory does not know.
IncomingSms fixtureSms(
  String name, {
  DateTime? receivedAt,
  Map<String, String> rename = const {},
}) {
  final f = _fixtures().firstWhere((f) => f['name'] == name);
  var body = f['body']! as String;
  rename.forEach((from, to) => body = body.replaceAll(from, to));
  return IncomingSms(
    sender: f['sender']! as String,
    body: RawText(body),
    receivedAt: receivedAt ?? DateTime.parse(f['receivedAt']! as String),
  );
}

/// Four debits (newest first: ICICI 12-08, SBI 12-07, HDFC 12-06, Axis 12-05)
/// and a newer credit that the chooser must skip.
final sampleMessages = [
  fixtureSms('hdfc_upi_sent', receivedAt: DateTime.utc(2026, 12, 6)),
  fixtureSms('sbi_upi_debit', receivedAt: DateTime.utc(2026, 12, 7)),
  fixtureSms('icici_upi_debit', receivedAt: DateTime.utc(2026, 12, 8)),
  fixtureSms('hdfc_upi_credit', receivedAt: DateTime.utc(2026, 12, 9)),
  fixtureSms('axis_upi_debit', receivedAt: DateTime.utc(2026, 12, 5, 6)),
];

/// The same four debits and credit as [sampleMessages], paid to shops the
/// merchant directory does not know, so every debit is uncategorised.
final unbrandedMessages = [
  fixtureSms(
    'hdfc_upi_sent',
    receivedAt: DateTime.utc(2026, 12, 6),
    rename: {'SWIGGY': 'RAMESH STALL'},
  ),
  fixtureSms(
    'sbi_upi_debit',
    receivedAt: DateTime.utc(2026, 12, 7),
    rename: {'CHAI POINT': 'MOHAN STALL'},
  ),
  fixtureSms(
    'icici_upi_debit',
    receivedAt: DateTime.utc(2026, 12, 8),
    rename: {'AMAZON PAY': 'LOCAL SHOP'},
  ),
  fixtureSms('hdfc_upi_credit', receivedAt: DateTime.utc(2026, 12, 9)),
  fixtureSms(
    'axis_upi_debit',
    receivedAt: DateTime.utc(2026, 12, 5, 6),
    rename: {'BIGBASKET': 'RAJU STORE'},
  ),
];

/// A real in-memory engine. The caller closes it.
///
/// Every classify is a full one by default ([fullClassifyDelay] zero), so a
/// test sees linked groups and patterns right after an ingest and leaves no
/// timer behind; pass a delay to exercise the fast tier (#134).
Future<FincyEngine> openMemoryEngine({
  Duration fullClassifyDelay = Duration.zero,
  QueryExecutor? executor,
}) {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  return FincyEngine.open(
    executor: executor ?? NativeDatabase.memory(),
    parserBundleJson: File('assets/parser/bundle.json').readAsStringSync(),
    merchantsJson: File('assets/parser/merchants.json').readAsStringSync(),
    shopWordsJson: File('assets/parser/shop_words.json').readAsStringSync(),
    fingerprintKey: List<int>.filled(32, 7),
    fullClassifyDelay: fullClassifyDelay,
  );
}

/// A real in-memory engine, closed at the end of the test.
Future<FincyEngine> openEngine(
  WidgetTester tester, {
  List<IncomingSms> messages = const [],
}) async {
  final engine = (await tester.runAsync(openMemoryEngine))!;
  if (messages.isNotEmpty) {
    // Balance gaps count from the first read: start it before the (past) test
    // messages arrive.
    await tester.runAsync(
      () => engine.balanceGaps(now: DateTime.utc(2026, 12)),
    );
    await tester.runAsync(() => engine.ingest(messages));
  }
  addTearDown(() => tester.runAsync(engine.close));
  return engine;
}

/// Containers a harness created (not a `ProviderScope`); [shellTest] disposes
/// them when the test body ends.
final ownedContainers = <ProviderContainer>[];

/// A widget test that unmounts the app before it ends: drift schedules a
/// timer when a ledger stream is cancelled, and the framework fails a test
/// that finishes with one pending.
void shellTest(
  String description,
  Future<void> Function(WidgetTester tester) body,
) {
  testWidgets(description, (tester) async {
    try {
      await body(tester);
    } finally {
      // Also when the body threw: an app left mounted keeps its ledger streams
      // open, and closing the engine then never returns (the whole file hangs).
      await tester.pumpWidget(const SizedBox());
      // A container the test owns outlives the widgets; its minute clock
      // timer must be gone before the framework checks for pending timers.
      for (final c in ownedContainers) {
        c.dispose();
      }
      ownedContainers.clear();
      await tester.pump(const Duration(seconds: 1));
    }
  });
}

/// Pumps the whole app on [engine] with the edge cases of UI_RULES.md §6 set
/// at the platform level.
Future<void> pumpApp(
  WidgetTester tester,
  FincyEngine engine, {
  bool dark = true,
  double textScale = 1,
  Size size = const Size(390, 844),
  bool reducedMotion = false,
  String initialLocation = '/home',
  DateTime? now,
  DateTime Function()? clock,
  bool? smsGranted = true,
  KeyStore? keys,
  FincyHostApi? host,
  TargetPlatform? platform,
  bool importOnOpen = false,
  bool settle = true,
  bool ambientMotion = false,
  ApiClient? api,
  List<Override> overrides = const [],
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1
    ..padding = const FakeViewPadding(top: 59, bottom: 34)
    ..viewPadding = const FakeViewPadding(top: 59, bottom: 34);
  tester.platformDispatcher
    ..textScaleFactorTestValue = textScale
    ..platformBrightnessTestValue = dark ? Brightness.dark : Brightness.light
    ..accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
      disableAnimations: reducedMotion,
    );
  addTearDown(() {
    tester.view.reset();
    tester.platformDispatcher.clearAllTestValues();
  });
  now ??= DateTime.utc(2026, 12, 9, 6);
  // The question before the push prompt was answered long ago, so the Splits
  // tab opens with nothing over it (push_test.dart covers the question).
  final store = keys ?? MemoryKeyStore();
  try {
    await store.write('push_permission_asked', [49]);
  } on Object {
    // A store that refuses writes reads as never asked.
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        engineProvider.overrideWithValue(engine),
        // Imports run only for a signed-in, ready user.
        if (!overrides.any((o) => o.origin == initialAuthStateProvider))
          initialAuthStateProvider.overrideWithValue(const Ready()),
        if (clock != null)
          nowProvider.overrideWith((ref) => clock())
        else
          nowProvider.overrideWithValue(now),
        ambientMotionProvider.overrideWithValue(ambientMotion),
        clockSourceProvider.overrideWithValue(clock ?? () => now!),
        if (smsGranted != null)
          smsPermissionGrantedProvider.overrideWithValue(smsGranted),
        keyStoreProvider.overrideWithValue(store),
        // Screens that read the server (the Splits tab) get an empty one;
        // tests that care pass their own in [overrides].
        if (api != null || !overrides.any((o) => o.origin == apiClientProvider))
          apiClientProvider.overrideWithValue(api ?? _emptyApi()),
        // A sign-out wipe reaches the host and Google; neither is real here.
        hostApiProvider.overrideWithValue(host ?? FakeHostApi()),
        if (!overrides.any((o) => o.origin == gmailAuthorizerProvider))
          gmailAuthorizerProvider.overrideWithValue(FakeGmailAuthorizer()),
        if (!overrides.any((o) => o.origin == gmailHttpClientProvider))
          gmailHttpClientProvider.overrideWithValue(FakeGmail().client),
        // No waits: an empty test inbox is read once, like before the retry.
        emptyReadRetriesProvider.overrideWithValue(const []),
        if (platform != null) platformProvider.overrideWithValue(platform),
        // The engine's own settled stream is covered by its tests: its drift
        // watch keeps a timer chain alive that `pump` cannot drain. Tests that
        // exercise the gate pass their own in [overrides].
        if (!overrides.any((o) => o.origin == settledProvider))
          settledProvider.overrideWith((ref) => Stream.value(true)),
        ...overrides,
      ],
      child: _lifecycle(
        importOnOpen,
        FincyApp(router: createRouter(initialLocation: initialLocation)),
      ),
    ),
  );
  // A screen holding an endless animation (Rings, Orb) cannot settle.
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(seconds: 1));
  }
}

Widget _lifecycle(bool on, Widget child) =>
    on ? ImportLifecycle(child: child) : child;

/// A backend with no groups and no balances.
ApiClient _emptyApi() {
  final api = FakeApi()
    ..on('GET', '/v1/groups', (_) => const FakeReply(200, []))
    ..on('GET', '/v1/balances', (_) => const FakeReply(200, []));
  return ApiHarness(api, session: oldSession).client;
}
