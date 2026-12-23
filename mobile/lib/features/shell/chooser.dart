import 'package:fincy_engine/fincy_engine.dart' show LedgerEntry;
import 'package:flutter/material.dart';

import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../transaction/entry_display.dart';
import '../../widgets/fincy_card.dart';

/// Opening runs the card for 520 ms with the bottom row starting 40 ms later;
/// closing is a 200 ms accelerate (MOTION.md §3). Durations are tokens.
final double _rowShare =
    FincyDurations.chooserRowDelay.inMilliseconds /
    FincyDurations.chooserOpen.inMilliseconds;
final double _cardEnd =
    FincyDurations.chooserCardEnd.inMilliseconds /
    FincyDurations.chooserOpen.inMilliseconds;

/// The + chooser card: "Split a recent payment" with up to three recent
/// debits, and the Split and Add expense row at the bottom, with Scan to pay
/// under it. [animation] runs
/// 0 (closed) to 1 (open); the scrim lives in the shell.
class Chooser extends StatefulWidget {
  const Chooser({
    super.key,
    required this.animation,
    required this.recents,
    required this.onChip,
    required this.onSplit,
    required this.onAddExpense,
    this.onScan,
  });

  final Animation<double> animation;
  final List<LedgerEntry> recents;
  final ValueChanged<LedgerEntry> onChip;
  final VoidCallback onSplit;
  final VoidCallback onAddExpense;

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
    final text = Theme.of(context).textTheme;

    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      label: l10n.navNew,
      child: _Rise(
        animation: _card,
        rise: Sizes.chooserCardRise,
        scaled: true,
        child: FincyCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (recents.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(
                    left: Space.s16,
                    top: Space.s16,
                    right: Space.s16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          l10n.chooserTitle,
                          style: text.titleSmall!.copyWith(color: colors.text2),
                        ),
                      ),
                      const SizedBox(height: Space.s12),
                      for (final entry in recents) ...[
                        _PayChip(
                          entry: entry,
                          onTap: () => widget.onChip(entry),
                        ),
                        const SizedBox(height: Space.s8),
                      ],
                    ],
                  ),
                ),
              _Rise(
                animation: _actions,
                rise: Sizes.chooserActionsRise,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: recents.isEmpty
                        ? null
                        : Border(top: BorderSide(color: colors.line)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Space.s16,
                      Space.s12,
                      Space.s16,
                      Space.s12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _ActionPill(
                                icon: Icons.call_split_rounded,
                                label: l10n.chooserSplit,
                                onTap: widget.onSplit,
                              ),
                            ),
                            const SizedBox(width: Space.s12),
                            Expanded(
                              child: _ActionPill(
                                icon: Icons.add_rounded,
                                label: l10n.chooserAddExpense,
                                onTap: widget.onAddExpense,
                              ),
                            ),
                          ],
                        ),
                        if (widget.onScan != null) ...[
                          const SizedBox(height: Space.s12),
                          _ActionPill(
                            icon: Icons.qr_code_scanner,
                            label: l10n.chooserScan,
                            onTap: widget.onScan!,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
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
    return Semantics(
      button: true,
      label: l10n.chooserRecentLabel(payee, amount),
      excludeSemantics: true,
      child: FincyCard(
        radius: Radii.card,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Space.minTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: LitTokens.padX,
              vertical: Space.s12,
            ),
            // The box is taller than the text: centre it (Padding alone
            // leaves the text at the top).
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                '$payee · $amount',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: FincyCard(
        radius: Radii.pill,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Space.minTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.s12,
              vertical: Space.s8,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: Space.s16, color: colors.text),
                const SizedBox(width: Space.s8),
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleSmall,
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
