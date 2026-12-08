import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/format.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../app/theme/txn_tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import 'entry_display.dart';
import 'txn_tile.dart';

/// One transaction as a list row, colour coded by type (#101): a tile (logo,
/// initial on a brand or neutral colour, or a type icon), the payee, the type
/// label in the type's colour with the time or date, and the amount in the
/// type's colour. Home Recent, the transactions list and its search results
/// all use it. A tap opens the detail, growing it out of the tapped row.
/// [now] (UTC) decides whether the row shows a time (today) or a date.
class TransactionRow extends StatelessWidget {
  const TransactionRow({
    super.key,
    required this.entry,
    required this.now,
    this.bundledLogos,
  });

  final LedgerEntry entry;
  final DateTime now;

  /// Merchants with a bundled logo, when a test supplies its own.
  final Set<String>? bundledLogos;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final kind = entry.txnKind;
    final tone = txnKindColor(colors.txn, kind);
    final today = formatIstDate(entry.occurredAt) == formatIstDate(now);
    final when = today
        ? formatIstTime(entry.occurredAt)
        : formatIstDate(entry.occurredAt);
    final payee = entry.payeeLabelText(l10n);
    final type = entry.typeLabel(l10n);
    final amount = AmountText(
      entry.amount,
      size: AmountSize.medium,
      color: tone,
      sign: kind == TxnKind.spend
          ? AmountSign.spend
          : kind == TxnKind.received
          ? AmountSign.income
          : AmountSign.none,
      prefix: kind == TxnKind.selfTransfer ? transferArrow : '',
    );

    return Semantics(
      container: true,
      button: true,
      label: l10n.txnRowSemantics(payee, type, when),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () {
            final box = context.findRenderObject()! as RenderBox;
            context.push(
              Routes.txn(entry.id),
              extra: box.localToGlobal(Offset.zero) & box.size,
            );
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: TxnTokens.rowMinHeight,
            ),
            child: LayoutBuilder(
              builder: (context, box) => Row(
                children: [
                  ExcludeSemantics(
                    child: TxnTile(entry: entry, bundledLogos: bundledLogos),
                  ),
                  const SizedBox(width: TxnTokens.tileGap),
                  Expanded(
                    child: ExcludeSemantics(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            payee,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleMedium,
                          ),
                          const SizedBox(height: Space.s4),
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: type,
                                  style: TextStyle(
                                    color: tone,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                TextSpan(text: ' ${l10n.txnRowWhen(when)}'),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall!.copyWith(
                              color: colors.text2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: Space.s12),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: box.maxWidth * Sizes.rowTrailingShare,
                    ),
                    child: amount,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
