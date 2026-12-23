import 'package:fincy/app/merchant_logo.dart';
import 'package:fincy/platform/contract.g.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/entries.dart';
import '../support/fake_host_api.dart';
import '../support/shell_harness.dart';

/// Payee labels (#102) and the original SMS sheet on the transaction screen.
void main() {
  final viewSms = find.byKey(const ValueKey('txn-view-sms'));

  LedgerEntry bare({
    Direction direction = Direction.credit,
    String bank = 'slice',
    PaymentMethod method = PaymentMethod.upi,
    TransferKind? transfer,
    TransferPeer? peer,
    Set<Channel> channels = const {Channel.sms},
  }) => LedgerEntry(
    id: 1,
    amount: const Paise(600000),
    direction: direction,
    ledgerClass: direction == Direction.credit
        ? LedgerClass.income
        : LedgerClass.spend,
    occurredAt: DateTime.utc(2026, 12, 7, 6),
    bank: bank,
    method: method,
    transfer: transfer,
    transferPeer: peer,
    channels: channels,
  );

  group('payee labels', () {
    Future<void> show(WidgetTester tester, LedgerEntry e) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/txn/1',
        overrides: [
          ledgerOf([e]),
        ],
      );
    }

    shellTest('both legs of a self-transfer name the other account', (
      tester,
    ) async {
      await show(
        tester,
        bare(
          peer: const TransferPeer(bank: 'HDFC', last4: '6033'),
        ),
      );
      expect(find.text('From your HDFC account ••6033'), findsOneWidget);
    });

    shellTest('a debit pair and a pair without digits', (tester) async {
      await show(
        tester,
        bare(
          direction: Direction.debit,
          peer: const TransferPeer(bank: 'HDFC', last4: '6033'),
        ),
      );
      expect(find.text('To your HDFC account ••6033'), findsOneWidget);
    });

    shellTest('a pair with no last four', (tester) async {
      await show(tester, bare(peer: const TransferPeer(bank: 'HDFC')));
      expect(find.text('From your HDFC account'), findsOneWidget);
    });

    shellTest('a debit pair with no last four', (tester) async {
      await show(
        tester,
        bare(
          direction: Direction.debit,
          peer: const TransferPeer(bank: 'HDFC'),
        ),
      );
      expect(find.text('To your HDFC account'), findsOneWidget);
    });

    shellTest('a card bill with no payee', (tester) async {
      await show(tester, bare(transfer: TransferKind.cardBill));
      expect(find.text('slice credit card bill'), findsOneWidget);
    });

    shellTest('method and bank, for UPI, card and other', (tester) async {
      await show(tester, bare());
      expect(find.text('UPI payment · slice'), findsOneWidget);
    });

    shellTest('card method', (tester) async {
      await show(tester, bare(method: PaymentMethod.card));
      expect(find.text('Card payment · slice'), findsOneWidget);
    });

    shellTest('other method', (tester) async {
      await show(tester, bare(method: PaymentMethod.other));
      expect(find.text('Payment · slice'), findsOneWidget);
    });

    shellTest('a typed-in entry with no label says it was added by you', (
      tester,
    ) async {
      await show(
        tester,
        bare(bank: manualBank, method: PaymentMethod.other, channels: const {}),
      );
      expect(find.text('Added by you'), findsWidgets);
      expect(viewSms, findsNothing);
    });
  });

  group('source label follows the channels', () {
    Future<void> show(WidgetTester tester, Set<Channel> channels) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/txn/1',
        overrides: [
          ledgerOf([bare(channels: channels)]),
        ],
      );
    }

    const cases = <(String, Set<Channel>, String)>[
      ('sms', {Channel.sms}, 'Bank SMS, read on this phone'),
      ('email', {Channel.email}, 'Bank email (Gmail)'),
      ('notification', {Channel.notification}, 'Payment app notification'),
      ('sms+email', {Channel.sms, Channel.email}, 'Bank SMS and email'),
      (
        'sms+notification',
        {Channel.sms, Channel.notification},
        'Bank SMS and app notification',
      ),
      (
        'email+notification',
        {Channel.email, Channel.notification},
        'Bank email and app notification',
      ),
      (
        'all',
        {Channel.sms, Channel.email, Channel.notification},
        'Bank SMS, email and app notification',
      ),
    ];
    for (final (name, channels, label) in cases) {
      shellTest(name, (tester) async {
        await show(tester, channels);
        expect(find.text(label), findsOneWidget);
      });
    }

    shellTest('the button is hidden for an email-only payment', (tester) async {
      await show(tester, {Channel.email});
      expect(viewSms, findsNothing);
    });
  });

  group('View original SMS', () {
    Future<FakeHostApi> open(
      WidgetTester tester, {
      TargetPlatform platform = TargetPlatform.android,
      int? inboxId = 77,
      SmsBodyMsg? stored,
    }) async {
      final base = fixtureSms('hdfc_upi_sent');
      final engine = await openEngine(
        tester,
        messages: [
          IncomingSms(
            sender: base.sender,
            body: base.body,
            receivedAt: base.receivedAt,
            inboxId: inboxId,
          ),
        ],
      );
      final host = FakeHostApi();
      if (stored != null) host.bodies[77] = stored;
      await pumpApp(
        tester,
        engine,
        host: host,
        platform: platform,
        initialLocation: '/txn/1',
      );
      return host;
    }

    shellTest('opens the message read live, with sender, time and note', (
      tester,
    ) async {
      final host = await open(
        tester,
        stored: SmsBodyMsg(
          found: true,
          sender: 'AD-TESTBK',
          body: 'Synthetic body text',
        ),
      );
      expect(host.calls, isNot(contains('read-body')));
      await tester.ensureVisible(viewSms);
      await tester.tap(viewSms);
      await tester.pumpAndSettle();
      expect(host.calls, contains('read-body'));
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Original SMS'),
        ),
        findsOneWidget,
      );
      expect(find.text('AD-TESTBK'), findsOneWidget);
      expect(find.text('Synthetic body text'), findsOneWidget);
      // The detail row and the sheet both show it.
      expect(find.text('5 Dec 2026, 6:49 pm'), findsNWidgets(2));
      expect(
        find.text("Read from your phone just now. Fincy doesn't keep a copy."),
        findsOneWidget,
      );
    });

    shellTest('says so when the message is no longer in the inbox', (
      tester,
    ) async {
      await open(tester);
      await tester.ensureVisible(viewSms);
      await tester.tap(viewSms);
      await tester.pumpAndSettle();
      expect(find.text('This SMS is no longer on your phone'), findsOneWidget);
    });

    shellTest('is hidden on iPhone', (tester) async {
      await open(tester, platform: TargetPlatform.iOS);
      expect(viewSms, findsNothing);
    });

    shellTest('finds the message by sender, time and amount without an id', (
      tester,
    ) async {
      final host = await open(tester, inboxId: null);
      host.foundBody = SmsBodyMsg(
        found: true,
        sender: 'AD-TESTBK',
        body: 'Found by the fallback',
      );
      await tester.ensureVisible(viewSms);
      await tester.tap(viewSms);
      await tester.pumpAndSettle();
      expect(host.calls, isNot(contains('read-body')));
      expect(find.text('Found by the fallback'), findsOneWidget);
      final args = host.findArgs!;
      expect(args[0], isNotNull); // the SMS sender
      expect(args[2], const Duration(minutes: 2).inMilliseconds);
      expect(args[3], matches(RegExp(r'^\d+\.\d\d$'))); // the amount
    });

    shellTest('falls back when the stored id no longer matches', (
      tester,
    ) async {
      // Id 77 is set but the inbox has nothing there (no stored body).
      final host = await open(tester);
      host.foundBody = SmsBodyMsg(
        found: true,
        sender: 'AD-TESTBK',
        body: 'Found after a stale id',
      );
      await tester.ensureVisible(viewSms);
      await tester.tap(viewSms);
      await tester.pumpAndSettle();
      expect(host.calls, contains('read-body'));
      expect(find.text('Found after a stale id'), findsOneWidget);
    });

    shellTest('is shown without an inbox id, and says it is gone', (
      tester,
    ) async {
      final host = await open(tester, inboxId: null);
      await tester.ensureVisible(viewSms);
      await tester.tap(viewSms);
      await tester.pumpAndSettle();
      expect(host.calls, isNot(contains('read-body')));
      expect(find.text('This SMS is no longer on your phone'), findsOneWidget);
    });
  });

  test('a logo is resolved only when its file is bundled', () {
    expect(merchantLogoAsset('petrol_pump'), isNull);
    expect(merchantLogoAsset(null), isNull);
    expect(
      merchantLogoAsset('swiggy', bundled: const {'swiggy'}),
      'assets/merchants/logos/swiggy.svg',
    );
  });
}
