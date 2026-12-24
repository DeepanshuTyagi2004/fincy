import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';

/// The part of a payment row that opens the payment (#130): a button
/// "Open payment [label]" that pushes the detail, growing it out of the row
/// as `TransactionRow` does. Rows with a checkbox keep the checkbox outside
/// it, so the tick and the open are separate targets.
class OpenPaymentBody extends StatelessWidget {
  const OpenPaymentBody({
    super.key,
    required this.id,
    required this.label,
    required this.child,
  });

  final int id;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    excludeSemantics: true,
    label: AppLocalizations.of(context).openPaymentSemantics(label),
    child: Builder(
      builder: (context) => InkWell(
        onTap: () {
          final box = context.findRenderObject()! as RenderBox;
          context.push(
            Routes.txn(id),
            extra: box.localToGlobal(Offset.zero) & box.size,
          );
        },
        child: child,
      ),
    ),
  );
}

/// The lines of a card or a header that are about one payment: a tap anywhere
/// on them is [onTap], which opens it. The words stay readable one by one.
class PaymentTap extends StatelessWidget {
  const PaymentTap({
    super.key,
    required this.label,
    required this.onTap,
    required this.children,
  });

  final String label;
  final VoidCallback onTap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    button: true,
    label: AppLocalizations.of(context).openPaymentSemantics(label),
    onTap: onTap,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Space.minTarget),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        ),
      ),
    ),
  );
}
