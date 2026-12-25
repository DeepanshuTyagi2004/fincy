import 'package:fincy_engine/fincy_engine.dart' show LedgerEntry;
import 'package:flutter/material.dart';

import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../transaction/entry_display.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/control_tap.dart';
import '../../widgets/fincy_icon_button.dart';
import '../../widgets/silk.dart';
import '../../widgets/poster_text.dart';

/// Opening runs the card for 520 ms with the bottom row starting 40 ms later;
/// closing is a 200 ms accelerate (MOTION.md §3). Durations are tokens.
final double _rowShare =
    FincyDurations.chooserRowDelay.inMilliseconds /
    FincyDurations.chooserOpen.inMilliseconds;
final double _cardEnd =
    FincyDurations.chooserCardEnd.inMilliseconds /
    FincyDurations.chooserOpen.inMilliseconds;

/// The + chooser, Split first: splitting a bill leads on silk, up to three
/// recent payments to split in one tap, then adding a payment or money
/// received, importing a statement and, when switched on, Scan to pay.
/// [animation] runs 0 (closed) to 1 (open); the scrim lives in the shell.
class Chooser extends StatefulWidget {
  const Chooser({
    super.key,
    required this.animation,
    required this.recents,
    required this.onChip,
    required this.onSplit,
    required this.onAddExpense,
    required this.onAddReceived,
    required this.onImport,
    required this.onClose,
    this.onScan,
  });

  final Animation<double> animation;
  final List<LedgerEntry> recents;
  final ValueChanged<LedgerEntry> onChip;
  final VoidCallback onSplit;
  final VoidCallback onAddExpense;
  final VoidCallback onAddReceived;
  final VoidCallback onImport;
  final VoidCallback onClose;

  /// "Scan to pay"; null while the feature is switched off, which hides it.
  final VoidCallback? onScan;

  @override
  State<Chooser> createState() => _ChooserState();
}

class _ChooserState extends State<Chooser> {
  // Created once and disposed with the card: each CurvedAnimation listens to
  // [Chooser.animation] until disposed.
  late final CurvedAnimation _card = CurvedAnimation(
    parent: widget.animation,
    curve: Interval(0, _cardEnd, curve: FincyCurves.overshoot),
    reverseCurve: FincyCurves.accelerate,
  );
  late final CurvedAnimation _actions = CurvedAnimation(
    parent: widget.animation,
    curve: Interval(_rowShare, 1, curve: FincyCurves.overshoot),
    reverseCurve: FincyCurves.accelerate,
  );

  @override
  void dispose() {
    _card.dispose();
    _actions.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final recents = widget.recents;
    final colors = context.fincyColors;
    final l10n = AppLocalizations.of(context);

    _Tile addPayment(bool row) => _Tile(
      icon: Icons.add_rounded,
      label: l10n.chooserAddPayment,
      onTap: widget.onAddExpense,
      row: row,
    );
    _Tile addReceived(bool row) => _Tile(
      icon: Icons.south_rounded,
      label: l10n.chooserAddReceived,
      onTap: widget.onAddReceived,
      row: row,
    );
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      label: l10n.navNew,
      child: _Rise(
        animation: _card,
        rise: Sizes.chooserCardRise,
        scaled: true,
        child: Material(
          color: colors.raised,
          borderRadius: BorderRadius.circular(Radii.card),
          child: Padding(
            padding: const EdgeInsets.all(Space.s12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const SizedBox(width: Space.s8),
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          l10n.chooserSheetTitle,
                          style: FincyType.heading.copyWith(color: colors.text),
                        ),
                      ),
                    ),
                    FincyIconButton(
                      key: const ValueKey('chooser-close'),
                      icon: Icons.close_rounded,
                      label: l10n.navClose,
                      onPressed: widget.onClose,
                    ),
                  ],
                ),
                const SizedBox(height: Space.s8),
                _SplitCard(onTap: widget.onSplit),
                if (recents.isNotEmpty) ...[
                  const SizedBox(height: Space.s12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.s8),
                    child: Semantics(
                      header: true,
                      child: Text(
                        l10n.chooserTitle,
                        style: FincyType.s.copyWith(color: colors.soft),
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.s8),
                  Wrap(
                    spacing: Space.s8,
                    runSpacing: Space.s8,
                    children: [
                      for (final entry in recents)
                        _PayChip(
                          entry: entry,
                          onTap: () => widget.onChip(entry),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: Space.s8),
                _Rise(
                  animation: _actions,
                  rise: Sizes.chooserActionsRise,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Side by side, stacked at large text so no word breaks.
                      if (stackButtons(context)) ...[
                        addPayment(true),
                        const SizedBox(height: Space.s8),
                        addReceived(true),
                      ] else
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: addPayment(false)),
                              const SizedBox(width: Space.s8),
                              Expanded(child: addReceived(false)),
                            ],
                          ),
                        ),
                      const SizedBox(height: Space.s8),
                      _Tile(
                        icon: Icons.description_outlined,
                        label: l10n.homeImportStatement,
                        onTap: widget.onImport,
                        row: true,
                      ),
                      if (widget.onScan != null) ...[
                        const SizedBox(height: Space.s8),
                        _Tile(
                          icon: Icons.qr_code_scanner,
                          label: l10n.chooserScan,
                          onTap: widget.onScan!,
                          row: true,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Split a bill" on silk, the chooser's first choice.
class _SplitCard extends StatelessWidget {
  const _SplitCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    return Semantics(
      button: true,
      label: l10n.chooserSplitBill,
      excludeSemantics: true,
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.card),
        child: ColoredBox(
          color: colors.ask,
          child: Silk(
            pigment: Pigments.brass,
            flowing: true,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                key: const ValueKey('chooser-split'),
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.all(Space.screen),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: Icon(
                          Icons.call_split_rounded,
                          color: colors.askInk,
                        ),
                      ),
                      const SizedBox(height: Space.s16),
                      PosterText(
                        l10n.chooserSplitBill,
                        style: FincyType.say26.copyWith(color: colors.askInk),
                      ),
                      const SizedBox(height: Space.s4),
                      Text(
                        l10n.chooserSplitBody,
                        style: FincyType.s.copyWith(color: colors.askSoft),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fades and lifts [child] with [animation]; the card also grows from its
/// bottom edge. The overshoot curve can pass 1, so opacity is clamped.
class _Rise extends StatelessWidget {
  const _Rise({
    required this.animation,
    required this.rise,
    required this.child,
    this.scaled = false,
  });

  final Animation<double> animation;
  final double rise;
  final bool scaled;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (context, child) {
      final v = animation.value;
      return Opacity(
        opacity: v.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, rise * (1 - v)),
          child: scaled
              ? Transform.scale(
                  scale:
                      FincyMotion.chooserStartScale +
                      (1 - FincyMotion.chooserStartScale) * v,
                  alignment: Alignment.bottomCenter,
                  child: child,
                )
              : child,
        ),
      );
    },
  );
}

class _PayChip extends StatelessWidget {
  const _PayChip({required this.entry, required this.onTap});

  final LedgerEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final payee = entry.payeeLabelText(l10n);
    final amount = AmountMask.of(context)
        ? maskedAmount
        : formatRupees(entry.amount);
    final colors = context.fincyColors;
    return Semantics(
      button: true,
      label: l10n.chooserRecentLabel(payee, amount),
      excludeSemantics: true,
      onTap: onTap,
      child: _Pressed(
        onTap: onTap,
        child: Text(
          '$payee · $amount',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: FincyType.p.copyWith(color: colors.text),
        ),
      ),
    );
  }
}

/// A filled block in a 48 dp target.
class _Pressed extends StatelessWidget {
  const _Pressed({required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.fincyColors.press,
      borderRadius: BorderRadius.circular(Radii.control),
    ),
    child: ControlTap(
      radius: Radii.control,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Space.minTarget),
        child: Padding(
          padding: const EdgeInsets.all(Space.s16),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            heightFactor: 1,
            widthFactor: 1,
            child: child,
          ),
        ),
      ),
    ),
  );
}

/// One of the chooser's other choices: an icon over its words, or beside them
/// with [row].
class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.row = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool row;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final words = Text(
      label,
      style: FincyType.p.copyWith(
        color: colors.text,
        fontWeight: FontWeight.w500,
      ),
    );
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: _Pressed(
        onTap: onTap,
        child: row
            ? Row(
                children: [
                  Icon(icon, color: colors.text),
                  const SizedBox(width: Space.s12),
                  Expanded(child: words),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, color: colors.text),
                  const SizedBox(height: Space.s24),
                  words,
                ],
              ),
      ),
    );
  }
}
