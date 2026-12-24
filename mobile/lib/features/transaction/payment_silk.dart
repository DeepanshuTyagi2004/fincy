import 'dart:math' as math;

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../app/format.dart';
import '../../app/routes.dart';
import '../../app/theme/control_tokens.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/silk_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../app/theme/txn_tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/asking_card.dart';
import '../../widgets/control_tap.dart';
import '../../widgets/fincy_icon_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/silk.dart';
import 'entry_display.dart';

/// The top of a payment's page: silk from edge to edge, under the status bar
/// too, with the payee, a very large amount and the date on it. Dark in both
/// themes, whatever its [pigment].
class PaymentSilk extends StatelessWidget {
  const PaymentSilk({
    super.key,
    required this.entry,
    required this.pigment,
    required this.onMore,
    this.customSemanticsActions,
  });

  final LedgerEntry entry;

  /// The colour of the payment's category; [Pigments.brass] while it has none.
  final Pigment pigment;
  final VoidCallback onMore;

  /// Screen reader actions, carried by the payee's own node.
  final Map<CustomSemanticsAction, VoidCallback>? customSemanticsActions;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final top = FincyContentInset.topOf(context);
    final coloured = pigment != Pigments.brass;
    final ground = coloured ? Pigments.groupGround(pigment) : colors.ask;
    final amount = formatRupees(entry.amount);
    final income = entry.sign == AmountSign.income;
    final spoken = amount.replaceFirst('₹', '');
    final theme = Theme.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: FincyScaffold.barsOver(colors.bg, dark: true),
      child: ColoredBox(
        color: ground,
        child: Silk(
          pigment: pigment,
          flowing: true,
          ground: ground,
          strength: coloured
              ? SilkTokens.groupStrength
              : SilkTokens.flowStrength,
          child: Theme(
            data: theme.copyWith(extensions: [colors.copyWith(ask: ground)]),
            child: OnAskCard(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: double.infinity,
                  minHeight:
                      top +
                      math.min(
                        TxnTokens.silkHeight,
                        MediaQuery.sizeOf(context).height * TxnTokens.silkShare,
                      ),
                ),
                child: Padding(
                  padding: EdgeInsets.only(
                    top: top + Space.s8,
                    bottom: TxnTokens.sheetOverlap + Space.s24,
                  ),
                  child: Builder(
                    builder: (context) => Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _bar(context, l10n),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: Space.screen,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(height: Space.s24),
                              Semantics(
                                header: true,
                                customSemanticsActions: customSemanticsActions,
                                child: Text(
                                  entry.payeeLabelText(l10n),
                                  maxLines: Sizes.payeeMaxLines,
                                  overflow: TextOverflow.ellipsis,
                                  style: FincyType.silkPayee.copyWith(
                                    color: colors.askInk,
                                  ),
                                ),
                              ),
                              const SizedBox(height: Space.s8),
                              Semantics(
                                label: switch (entry.sign) {
                                  AmountSign.income => l10n.amountReceivedLabel(
                                    spoken,
                                  ),
                                  AmountSign.spend => l10n.amountSpentLabel(
                                    spoken,
                                  ),
                                  AmountSign.none => l10n.amountLabel(spoken),
                                },
                                excludeSemantics: true,
                                child: Theme(
                                  // The figure reads the asking card's ink, which
                                  // OnAskCard swaps with the page's.
                                  data: theme,
                                  child: AskFigure(
                                    amount: income ? '+$amount' : amount,
                                    style: amount.length > TxnTokens.silkDigits
                                        ? FincyType.silkAmountLong
                                        : FincyType.silkAmount,
                                  ),
                                ),
                              ),
                              const SizedBox(height: Space.s12),
                              Text(
                                l10n.txnWhenValue(
                                  formatIstDate(entry.occurredAt),
                                  formatIstTime(entry.occurredAt),
                                ),
                                style: FincyType.body.copyWith(
                                  color: colors.askSoft,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Back and More.
  Widget _bar(BuildContext context, AppLocalizations l10n) =>
      // 8 in, so the icons line up with the words' 20 margin.
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.s8),
        child: Row(
          children: [
            SizedBox.square(
              dimension: Space.minTarget,
              child: FincyBackButton(
                color: context.fincyColors.text,
                onPressed: () =>
                    context.canPop() ? context.pop() : context.go(Routes.home),
              ),
            ),
            const Spacer(),
            FincyIconButton(
              key: const ValueKey('txn-more'),
              icon: Icons.more_horiz_rounded,
              label: l10n.splitsMoreLabel,
              onPressed: onMore,
            ),
          ],
        ),
      );
}

/// [silk] with [sheet] rising over its foot. The silk stays where it is while
/// the page scrolls, and the sheet slides over it.
class SilkPage extends StatefulWidget {
  const SilkPage({super.key, required this.silk, required this.sheet});

  final Widget silk;
  final Widget sheet;

  @override
  State<SilkPage> createState() => _SilkPageState();
}

class _SilkPageState extends State<SilkPage> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return SingleChildScrollView(
      controller: _scroll,
      // No bounce: it would open a gap between the silk and the sheet.
      physics: const ClampingScrollPhysics(),
      padding: EdgeInsets.only(bottom: FincyContentInset.of(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedBuilder(
            animation: _scroll,
            builder: (context, child) => Transform.translate(
              offset: Offset(0, _scroll.hasClients ? _scroll.offset : 0),
              child: child,
            ),
            child: widget.silk,
          ),
          Transform.translate(
            offset: const Offset(0, -TxnTokens.sheetOverlap),
            child: AnnotatedRegion<SystemUiOverlayStyle>(
              value: FincyScaffold.barsOver(
                colors.bg,
                dark: Theme.of(context).brightness == Brightness.dark,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.bg,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(TxnTokens.sheetOverlap),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.only(
                    left: Space.s12,
                    top: Space.s24,
                    right: Space.s12,
                  ),
                  child: widget.sheet,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One of a page's round buttons: an icon in a circle over a short word.
/// [label] is what a screen reader says when the word alone is too short.
class RoundAction extends StatelessWidget {
  const RoundAction({
    super.key,
    required this.icon,
    required this.word,
    required this.onTap,
    this.label,
    this.filled = false,
  });

  final IconData icon;
  final String word;
  final String? label;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Semantics(
      container: true,
      button: true,
      label: label ?? word,
      excludeSemantics: true,
      onTap: onTap,
      child: ControlTap(
        onTap: onTap,
        radius: Radii.control,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.s4),
          child: Column(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: filled ? colors.accent : colors.press,
                ),
                child: SizedBox.square(
                  dimension: ControlTokens.buttonHeight,
                  child: Icon(
                    thinIcon(icon),
                    size: ControlTokens.icon,
                    color: filled ? colors.onAccent : colors.text,
                  ),
                ),
              ),
              const SizedBox(height: Space.s8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  word,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall!.copyWith(color: colors.text),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
