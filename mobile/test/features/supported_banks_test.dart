import 'dart:async';

import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/banks/bank_request.dart';
import 'package:fincy/features/banks/supported_banks_page.dart';
import 'package:fincy/features/onboarding/email_page.dart';
import 'package:fincy/widgets/fincy_bottom_sheet.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy_engine/fincy_engine.dart' show FincyEngine;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';
import '../support/flow_harness.dart';
import '../support/pump_fincy.dart' show smallPhone;
import '../support/shell_harness.dart';

/// Tall enough that every row is built.
const _tall = Size(390, 12000);

final _requestButton = find.widgetWithText(FincyButton, "My bank isn't listed");

/// The name field inside the open request sheet.
final _sheetField = find.descendant(
  of: find.byType(FincyBottomSheet),
  matching: find.byType(TextField),
);

class _Rig {
  _Rig() {
    api = FakeApi()
      ..on('POST', '/v1/bank-requests', (_) => const FakeReply(204));
    harness = ApiHarness(api, session: oldSession);
  }

  late final FakeApi api;
  late final ApiHarness harness;

  Future<void> profile(
    WidgetTester tester,
    FincyEngine engine, {
    Size size = _tall,
    double textScale = 1,
    bool dark = true,
    int unread = 0,
  }) => pumpApp(
    tester,
    engine,
    size: size,
    textScale: textScale,
    dark: dark,
    reducedMotion: true,
    initialLocation: Routes.supportedBanks,
    api: harness.client,
    overrides: [
      if (unread > 0)
        unreadSenderCountProvider.overrideWith((ref) async => unread),
    ],
  );

  Future<void> request(WidgetTester tester, String name) async {
    await tester.tap(_requestButton);
    await tester.pumpAndSettle();
    await tester.enterText(_sheetField, name);
    await tester.pump();
    await tester.tap(find.widgetWithText(FincyButton, 'Send request'));
  }
}

void main() {
  shellTest('lists banks grouped by kind and filters by search', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await _Rig().profile(tester, engine);
    expect(find.text('Supported banks'), findsOneWidget);
    for (final heading in [
      'Banks',
      'Small finance banks',
      'Payments banks',
      'Wallets',
      'Cards',
    ]) {
      expect(find.text(heading), findsOneWidget);
    }
    expect(find.text('HDFC Bank'), findsOneWidget);
    expect(find.text('MobiKwik'), findsOneWidget);
    expect(find.text('Found on your phone'), findsNothing);

    await tester.enterText(find.byType(TextField), '  kwik ');
    await tester.pump();
    expect(find.text('MobiKwik'), findsOneWidget);
    expect(find.text('HDFC Bank'), findsNothing);
    expect(find.text('Banks'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    expect(find.text('No bank matches'), findsOneWidget);
    expect(_requestButton, findsOneWidget);
  });

  shellTest('found-on-your-phone banks show a tick', (tester) async {
    final engine = await openEngine(tester, messages: sampleMessages);
    await _Rig().profile(tester, engine);
    expect(find.text('Found on your phone'), findsOneWidget);
    expect(find.text('We saw messages', skipOffstage: false), findsNothing);
    // HDFC, SBI, ICICI and Axis sent the sample messages; one row each.
    expect(find.byIcon(Icons.check_circle), findsNWidgets(4));
    expect(find.bySemanticsLabel('HDFC Bank, found on your phone'), findsOne);
    // A found bank is listed once, in its own section.
    expect(find.text('HDFC Bank'), findsOneWidget);
    expect(find.text('Slice'), findsOneWidget);
  });

  shellTest('unreadable senders show the request prompt with the count', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await _Rig().profile(tester, engine, unread: 3);
    expect(
      find.text("We saw messages from 3 senders we can't read yet."),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FincyButton, 'Request your bank'));
    await tester.pumpAndSettle();
    expect(_sheetField, findsOneWidget);
  });

  shellTest('one unreadable sender is singular', (tester) async {
    final engine = await openEngine(tester);
    await _Rig().profile(tester, engine, unread: 1);
    expect(
      find.text("We saw messages from 1 sender we can't read yet."),
      findsOneWidget,
    );
  });

  shellTest('request my bank sends the typed name and confirms', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    final rig = _Rig();
    await rig.profile(tester, engine);
    await rig.request(tester, '  Kotak Mahindra ');
    await tester.pumpAndSettle();
    final post = rig.api.requests.singleWhere((r) => r.method == 'POST');
    expect(post.path, '/v1/bank-requests');
    expect(post.body, {'bankName': 'Kotak Mahindra'});
    expect(find.text("Thanks. We'll add Kotak Mahindra soon."), findsOneWidget);
    await tester.tap(find.widgetWithText(FincyButton, 'Done'));
    await tester.pumpAndSettle();
    expect(find.byType(FincyBottomSheet), findsNothing);
  });

  shellTest('a name under two letters cannot be sent', (tester) async {
    final engine = await openEngine(tester);
    final rig = _Rig();
    await rig.profile(tester, engine);
    await tester.tap(_requestButton);
    await tester.pumpAndSettle();
    final send = find.widgetWithText(FincyButton, 'Send request');
    expect(tester.widget<FincyButton>(send).onPressed, isNull);
    await tester.enterText(_sheetField, ' A ');
    await tester.pump();
    expect(tester.widget<FincyButton>(send).onPressed, isNull);
    await tester.enterText(_sheetField, 'AU');
    await tester.pump();
    expect(tester.widget<FincyButton>(send).onPressed, isNotNull);
    expect(bankNameMaxLength, 80);
  });

  shellTest('the daily limit says so instead of blaming the connection', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    final rig = _Rig();
    rig.api.on('POST', '/v1/bank-requests', (_) => const FakeReply(429));
    await rig.profile(tester, engine);
    await rig.request(tester, 'Kotak Mahindra');
    await tester.pumpAndSettle();
    const limit = 'You have sent 5 requests today. Try again tomorrow.';
    expect(find.text(limit), findsOneWidget);
    expect(find.textContaining('Could not send'), findsNothing);
    await tester.enterText(_sheetField, 'Kotak Mahindra Bank');
    await tester.pump();
    expect(find.text(limit), findsNothing);
  });

  shellTest('a failed request says it could not send and keeps nothing', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    final rig = _Rig();
    rig.api.on('POST', '/v1/bank-requests', (_) => const FakeReply(500));
    await rig.profile(tester, engine);
    await rig.request(tester, 'Kotak Mahindra');
    await tester.pumpAndSettle();
    expect(
      find.text("Could not send. Try again when you're online."),
      findsOneWidget,
    );
    expect(find.textContaining('Thanks'), findsNothing);
    // Typing again clears the message and the request can be retried.
    await tester.enterText(_sheetField, 'Kotak Mahindra Bank');
    await tester.pump();
    expect(find.textContaining('Could not send'), findsNothing);
  });

  shellTest('closing the sheet while a request is out is safe', (tester) async {
    final engine = await openEngine(tester);
    final rig = _Rig();
    final release = Completer<void>();
    rig.api.gate = release.future;
    await rig.profile(tester, engine);
    await rig.request(tester, 'Kotak Mahindra');
    await tester.pump();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byType(FincyBottomSheet), findsNothing);
    release.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  shellTest('in onboarding Continue advances to the next step', (tester) async {
    final f = await pumpFlow(
      tester,
      initial: const Onboarding(OnboardingStep.banks),
    );
    expect(find.text('Make sure your bank is listed'), findsOneWidget);
    expect(find.widgetWithText(FincyButton, 'Continue'), findsOneWidget);
    await tester.tap(find.widgetWithText(FincyButton, 'Continue'));
    await tester.pumpAndSettle();
    expect(find.byType(EmailPage), findsOneWidget);
    expect(f.auth, isA<Onboarding>());
  });

  shellTest('in onboarding the request button opens the sheet', (tester) async {
    final f = await pumpFlow(
      tester,
      initial: const Onboarding(OnboardingStep.banks),
    );
    await tester.tap(_requestButton);
    await tester.pumpAndSettle();
    expect(_sheetField, findsOneWidget);
    expect(f.auth, isA<Onboarding>());
  });

  for (final dark in [true, false]) {
    shellTest('works at 200% text on a small phone (dark: $dark)', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await _Rig().profile(
        tester,
        engine,
        size: smallPhone,
        textScale: 2,
        dark: dark,
        unread: 12,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Supported banks'), findsOneWidget);
      await tester.scrollUntilVisible(
        _requestButton,
        500,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text("My bank isn't listed"), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
