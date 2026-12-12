import 'package:fincy/app/format.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/splits/split_form.dart';
import 'package:fincy/features/transaction/payment_detail_parts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

void main() {
  shellTest('a swipe on the amount card opens the drawer for this payment', (
    tester,
  ) async {
    await openSplits(
      tester,
      splitsApi(),
      clock: () => DateTime.utc(2026, 12, 12, 6),
      messages: [
        fixtureSms('icici_upi_debit', receivedAt: DateTime.utc(2026, 12, 8)),
      ],
    );
    final context = tester.element(find.byType(Scaffold).first);
    final engine = ProviderScope.containerOf(context).read(engineProvider);
    final e = (await tester.runAsync(() => engine.watchLedger().first))!.single;
    GoRouter.of(context).push('/txn/${e.id}');
    await tester.pumpAndSettle();

    final amountCard = find.byType(PaymentHero);
    await tester.drag(amountCard, const Offset(-250, 0));
    await tester.pumpAndSettle();

    final args = tester.widget<SplitForm>(find.byType(SplitForm)).args;
    expect(args.paise, e.paidAmount.value);
    expect(args.txnId, e.id);
    expect(args.note, isNotEmpty);
    expect(args.occurredOn, istDay(e.occurredAt));
    // The header names the payment: amount, payee and the Today card's line.
    expect(args.payee, args.note);
    expect(args.sourceLine, contains(e.bank));
    expect(find.textContaining('Split ₹'), findsOneWidget);
    expect(find.text(args.sourceLine!), findsOneWidget);
  });

  shellTest('a swipe anywhere on the payment page opens the drawer', (
    tester,
  ) async {
    await openSplits(
      tester,
      splitsApi(),
      clock: () => DateTime.utc(2026, 12, 12, 6),
      messages: [
        fixtureSms('icici_upi_debit', receivedAt: DateTime.utc(2026, 12, 8)),
      ],
    );
    final context = tester.element(find.byType(Scaffold).first);
    final engine = ProviderScope.containerOf(context).read(engineProvider);
    final e = (await tester.runAsync(() => engine.watchLedger().first))!.single;
    GoRouter.of(context).push('/txn/${e.id}');
    await tester.pumpAndSettle();

    // On the detail rows, below the amount card.
    await tester.drag(find.text('When'), const Offset(-250, 0));
    await tester.pumpAndSettle();

    expect(tester.widget<SplitForm>(find.byType(SplitForm)).args.txnId, e.id);
  });

  shellTest('the amount card is centred on the page', (tester) async {
    await openSplits(
      tester,
      splitsApi(),
      clock: () => DateTime.utc(2026, 12, 12, 6),
      messages: [
        fixtureSms('icici_upi_debit', receivedAt: DateTime.utc(2026, 12, 8)),
      ],
    );
    final context = tester.element(find.byType(Scaffold).first);
    final engine = ProviderScope.containerOf(context).read(engineProvider);
    final e = (await tester.runAsync(() => engine.watchLedger().first))!.single;
    GoRouter.of(context).push('/txn/${e.id}');
    await tester.pumpAndSettle();
    final width = tester.getSize(find.byType(Scaffold).last).width;
    expect(
      tester.getCenter(find.byType(PaymentHero)).dx,
      closeTo(width / 2, 1),
    );
  });
}
