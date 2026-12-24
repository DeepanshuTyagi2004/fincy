import 'package:fincy/app/import_controller.dart' show platformProvider;
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/features/transaction/payment_detail_parts.dart';
import 'package:fincy/features/transaction/original_sms.dart';
import 'package:fincy/features/transaction/txn_tile.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/entries.dart';
import '../support/pump_fincy.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  List<Override> overrides = const [],
}) => pumpFincy(
  tester,
  ProviderScope(
    overrides: [ambientMotionProvider.overrideWithValue(false), ...overrides],
    child: Scaffold(body: SingleChildScrollView(child: child)),
  ),
);

/// Records the locations pushed, standing in for the app's router.
class _PushRecorder extends Fake implements GoRouter {
  final pushed = <String>[];

  @override
  Future<T?> push<T extends Object?>(String location, {Object? extra}) async {
    pushed.add(location);
    return null;
  }
}

void main() {
  final sms = SourceSmsRef(receivedAt: DateTime.utc(2026, 12, 8, 16, 12));

  testWidgets('compact rows merge method into Paid from', (tester) async {
    await _pump(tester, PaymentDetailRows(entry: entry(), compact: true));
    expect(find.text('Paid from'), findsOneWidget);
    expect(find.text('HDFC ••4521 · UPI'), findsOneWidget);
    expect(find.text('Method'), findsNothing);
  });

  testWidgets('compact rows without last four', (tester) async {
    await _pump(
      tester,
      PaymentDetailRows(entry: entry(last4: null), compact: true),
    );
    expect(find.text('HDFC · UPI'), findsOneWidget);
  });

  testWidgets('full rows keep the Method row', (tester) async {
    await _pump(tester, PaymentDetailRows(entry: entry()));
    expect(find.text('HDFC ••4521'), findsOneWidget);
    expect(find.text('Method'), findsOneWidget);
    expect(find.text('Bank SMS, read on this phone'), findsOneWidget);
  });

  testWidgets('full rows without last four show the bank only', (tester) async {
    await _pump(tester, PaymentDetailRows(entry: entry(last4: null)));
    expect(find.text('HDFC'), findsOneWidget);
  });

  testWidgets('compact source label is short', (tester) async {
    await _pump(tester, PaymentDetailRows(entry: entry(), compact: true));
    expect(find.text('Bank SMS'), findsOneWidget);
    expect(find.text('Bank SMS, read on this phone'), findsNothing);
  });

  testWidgets('compact keeps a longer source label as is', (tester) async {
    await _pump(
      tester,
      PaymentDetailRows(
        entry: LedgerEntry(
          id: 1,
          amount: const Paise(48600),
          direction: Direction.debit,
          ledgerClass: LedgerClass.spend,
          occurredAt: DateTime.utc(2026, 12, 8, 16, 12),
          bank: 'HDFC',
          method: PaymentMethod.upi,
          channels: const {Channel.email},
        ),
        compact: true,
      ),
    );
    expect(find.text('Bank email (Gmail)'), findsOneWidget);
  });

  testWidgets('an entry added from a balance gap shows as added by you', (
    tester,
  ) async {
    // It names the bank and account it repairs, but no message stands behind
    // it: it is not a bank SMS.
    await _pump(
      tester,
      PaymentDetailRows(
        entry: entry(bank: 'Canara', last4: '1234', channels: const {}),
      ),
    );
    expect(find.text('Added by you'), findsOneWidget);
    expect(find.text('Bank SMS, read on this phone'), findsNothing);
    expect(find.text('Method'), findsNothing);
  });

  testWidgets('a manual entry shows only When and Source', (tester) async {
    await _pump(
      tester,
      PaymentDetailRows(
        entry: entry(bank: manualBank, channels: const {}),
      ),
    );
    expect(find.text('Method'), findsNothing);
    expect(find.text('Added by you'), findsOneWidget);
  });

  testWidgets('hero shows pills and why by default', (tester) async {
    await _pump(
      tester,
      PaymentHero(entry: entry(category: 'food')),
      overrides: [
        patternsProvider.overrideWith((ref) => Stream.value(const [])),
      ],
    );
    // The category chip stands where the direction pill was.
    expect(find.text('Food'), findsOneWidget);
    expect(find.text('Swiggy'), findsOneWidget);
  });

  testWidgets('hero without pills', (tester) async {
    await _pump(
      tester,
      PaymentHero(entry: entry(category: 'food'), showPills: false),
    );
    expect(find.text('Swiggy'), findsOneWidget);
    expect(find.text('Spent'), findsNothing);
  });

  testWidgets('hero shows the same logo as the transaction row', (
    tester,
  ) async {
    await _pump(
      tester,
      PaymentHero(
        entry: entry(counterparty: 'Blinkit', merchantId: 'blinkit'),
        showPills: false,
      ),
    );
    final logo = find.descendant(
      of: find.byType(TxnTile),
      matching: find.byWidgetPredicate((w) => w is SvgPicture || w is Image),
    );
    expect(logo, findsOneWidget);
    // Drawn at the hero size, not the row's.
    expect(tester.getRect(find.byType(TxnTile)).width, Sizes.heroTile);
  });

  for (final (method, icon) in [
    (PaymentMethod.card, Icons.credit_card_outlined),
    (PaymentMethod.other, Icons.receipt_long_outlined),
  ]) {
    testWidgets('hero with no initials to show says how it was paid: '
        '${method.name}', (tester) async {
      await _pump(
        tester,
        PaymentHero(
          entry: entry(counterparty: '***', method: method),
          showPills: false,
        ),
      );
      expect(find.byIcon(icon), findsOneWidget);
    });
  }

  group('ViewOriginalSms', () {
    final button = find.byKey(const ValueKey('txn-view-sms'));
    List<Override> on(TargetPlatform p, {SourceSmsRef? source}) => [
      platformProvider.overrideWithValue(p),
      sourceSmsProvider.overrideWith((ref, id) async => source),
    ];

    testWidgets('shown on Android with a source', (tester) async {
      await _pump(
        tester,
        ViewOriginalSms(entry: entry()),
        overrides: on(TargetPlatform.android, source: sms),
      );
      expect(button, findsOneWidget);
    });

    testWidgets('hidden off Android or with no source', (tester) async {
      await _pump(
        tester,
        ViewOriginalSms(entry: entry()),
        overrides: on(TargetPlatform.iOS, source: sms),
      );
      expect(button, findsNothing);
      await _pump(
        tester,
        ViewOriginalSms(entry: entry()),
        overrides: on(TargetPlatform.android),
      );
      expect(button, findsNothing);
    });

    testWidgets('hidden for a manual entry', (tester) async {
      await _pump(
        tester,
        ViewOriginalSms(
          entry: entry(bank: manualBank, channels: const {}),
        ),
        overrides: on(TargetPlatform.android, source: sms),
      );
      expect(button, findsNothing);
    });
  });

  testWidgets('PayeeMonth counts the payee in the month', (tester) async {
    final a = entry();
    final b = entry(id: 2, at: DateTime.utc(2026, 12, 5, 6));
    await _pump(
      tester,
      PayeeMonth(entry: a),
      overrides: [
        ledgerOf([a, b]),
        nowProvider.overrideWithValue(DateTime.utc(2026, 12, 9)),
      ],
    );
    await tester.pumpAndSettle();
    expect(find.text('To Swiggy this month'), findsOneWidget);
    expect(find.textContaining('2 payments'), findsOneWidget);
  });

  testWidgets('a tap on a PayeeMonth day opens that day in the calendar', (
    tester,
  ) async {
    final a = entry();
    final router = _PushRecorder();
    await _pump(
      tester,
      InheritedGoRouter(
        goRouter: router,
        child: PayeeMonth(entry: a),
      ),
      overrides: [
        ledgerOf([a]),
        nowProvider.overrideWithValue(DateTime.utc(2026, 12, 9)),
      ],
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('To Swiggy this month'));
    await tester.pumpAndSettle();
    expect(router.pushed, ['/calendar?m=2026-12&d=08']);
  });

  testWidgets('a linked group reads as Linked with a plain account label', (
    tester,
  ) async {
    await _pump(
      tester,
      PaymentHero(entry: entry(ledgerClass: LedgerClass.grouped)),
      overrides: [
        patternsProvider.overrideWith((ref) => Stream.value(const [])),
      ],
    );
    expect(find.byIcon(Icons.link_rounded), findsOneWidget);
    expect(find.text('Linked'), findsOneWidget);
  });
}
