import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/format.dart';
import '../../app/providers.dart' show nowProvider;
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/morph.dart';
import '../../widgets/states.dart';
import 'splits_widgets.dart' show TicketCountdown;

/// Splits a day that go straight through, and after a wait (decision #65).
/// Only words and boxes: the server decides.
const _free = 3;
const _waited = 2;

/// The free-plan wait: asks the server for a ticket, counts 10 seconds, then
/// hands it to [onResult] on a tap (null when the user gives up). [splitsToday]
/// is shown when known; [continueLabel] names what follows.
class SplitWaitView extends StatelessWidget {
  const SplitWaitView({
    super.key,
    required this.onResult,
    required this.onPremium,
    required this.continueLabel,
    required this.thenLabel,
    this.splitsToday,
  });

  final ValueChanged<String?> onResult;

  /// Opens the paywall; null hides the button.
  final VoidCallback? onPremium;
  final String continueLabel;
  final String thenLabel;
  final int? splitsToday;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final soft = FincyType.p.copyWith(color: colors.soft);
    final today = splitsToday;
    return TicketCountdown(
      builder:
          (
            context, {
            required ticket,
            required remaining,
            required failed,
            required reload,
          }) {
            Widget view() {
              if (failed) {
                return ErrorState(
                  title: l10n.splitsWaitErrorTitle,
                  message: l10n.splitsErrorMessage,
                  actionLabel: l10n.splitsErrorRetry,
                  onAction: reload,
                  secondaryLabel: l10n.splitsNotNow,
                  onSecondary: () => onResult(null),
                );
              }
              if (ticket == null) {
                return LoadingState(message: l10n.splitsWaitLoading);
              }
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      today == null
                          ? l10n.splitsWaitTitle
                          : l10n.splitsWaitNth(today + 1),
                      style: FincyType.say34,
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  Text(l10n.splitsWaitBody, style: soft),
                  if (today != null) ...[
                    const SizedBox(height: Space.s24),
                    SplitUseBoxes(used: today, current: today),
                  ],
                  const SizedBox(height: Space.s32),
                  Semantics(
                    liveRegion: true,
                    label: l10n.splitsWaitSemantics(remaining),
                    child: ExcludeSemantics(
                      child: Column(
                        children: [
                          // Large text and narrow sheets shrink it to fit.
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '$remaining',
                              style: FincyType.n200,
                              textScaler: TextScaler.noScaling,
                            ),
                          ),
                          const SizedBox(height: Space.s8),
                          Text(
                            thenLabel,
                            textAlign: TextAlign.center,
                            style: soft,
                          ),
                          const SizedBox(height: Space.s16),
                          SizedBox(
                            width: SplitsTokens.drainWidth,
                            child: LinearProgressIndicator(
                              value: remaining / SplitsTokens.waitSeconds,
                              color: colors.text,
                              backgroundColor: colors.line,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.s32),
                  FincyButton(
                    key: const ValueKey('split-wait-continue'),
                    label: continueLabel,
                    onPressed: remaining > 0 ? null : () => onResult(ticket),
                  ),
                  if (onPremium != null) ...[
                    const SizedBox(height: Space.s8),
                    FincyButton(
                      kind: FincyButtonKind.secondary,
                      label: l10n.splitsSkipWait,
                      onPressed: onPremium,
                    ),
                  ],
                  const SizedBox(height: Space.s8),
                  FincyButton(
                    kind: FincyButtonKind.text,
                    label: l10n.splitsNotNow,
                    onPressed: () => onResult(null),
                  ),
                ],
              );
            }

            final shown = view();
            return Morph(
              child: KeyedSubtree(
                key: ValueKey(shown.runtimeType),
                child: shown,
              ),
            );
          },
    );
  }
}

/// The daily limit: what was used and how long until 12 am IST, when the free
/// splits come back.
class SplitLimitView extends ConsumerStatefulWidget {
  const SplitLimitView({
    super.key,
    required this.onPremium,
    required this.onNotNow,
  });

  /// Opens the paywall; null hides the button.
  final VoidCallback? onPremium;
  final VoidCallback onNotNow;

  @override
  ConsumerState<SplitLimitView> createState() => _SplitLimitViewState();
}

class _SplitLimitViewState extends ConsumerState<SplitLimitView> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Duration _left() {
    final now = ref.read(nowProvider);
    final today = istDay(now);
    final next = istDayStartUtc(today.year, today.month, today.day + 1);
    final left = next.difference(now);
    return left.isNegative ? Duration.zero : left;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final soft = FincyType.p.copyWith(color: colors.soft);
    final left = _left();
    final hours = left.inHours;
    final minutes = left.inMinutes % 60;
    final seconds = left.inSeconds % 60;
    TextSpan part(String value, String unit) => TextSpan(
      children: [
        TextSpan(text: value),
        TextSpan(
          text: '$unit ',
          style: FincyType.body.copyWith(color: colors.soft),
        ),
      ],
    );
    String two(int n) => n.toString().padLeft(2, '0');
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SplitUseBoxes(used: _free + _waited),
        const SizedBox(height: Space.s32),
        Semantics(
          header: true,
          child: Text(l10n.splitsLimitTitle, style: FincyType.say34),
        ),
        const SizedBox(height: Space.s24),
        Text(l10n.splitsLimitBody, style: soft),
        const SizedBox(height: Space.s12),
        Semantics(
          label: l10n.splitsLimitLeft(hours, minutes),
          child: ExcludeSemantics(
            child: FittedBox(
              alignment: AlignmentDirectional.centerStart,
              fit: BoxFit.scaleDown,
              child: Text.rich(
                TextSpan(
                  children: [
                    part('$hours', l10n.splitsUnitHours),
                    const TextSpan(text: ' '),
                    part(two(minutes), l10n.splitsUnitMinutes),
                    const TextSpan(text: ' '),
                    part(two(seconds), l10n.splitsUnitSeconds),
                  ],
                ),
                style: FincyType.n60,
              ),
            ),
          ),
        ),
        const SizedBox(height: Space.s32),
        if (widget.onPremium != null) ...[
          FincyButton(
            label: l10n.splitsSeePremium,
            onPressed: widget.onPremium,
          ),
          const SizedBox(height: Space.s8),
        ],
        FincyButton(
          kind: FincyButtonKind.text,
          label: l10n.splitsNotNow,
          onPressed: widget.onNotNow,
        ),
      ],
    );
  }
}

/// Five boxes: three free splits and two after a wait. The [used] ones are
/// filled, the wait ones striped once used or [current].
class SplitUseBoxes extends StatelessWidget {
  const SplitUseBoxes({super.key, required this.used, this.current});

  final int used;
  final int? current;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final small = FincyType.s.copyWith(color: colors.soft);
    Widget box(int i) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.s4),
        child: CustomPaint(
          painter: _Box(
            fill: i < _free && i < used,
            striped: i >= _free && (i < used || i == current),
            ink: colors.text,
            edge: colors.faint,
          ),
          child: const SizedBox(height: SplitsTokens.useBoxHeight),
        ),
      ),
    );
    return Semantics(
      container: true,
      label: l10n.splitsUseBoxes(used, _free + _waited),
      child: ExcludeSemantics(
        child: Column(
          children: [
            Row(
              children: [
                for (var i = 0; i < _free; i++) box(i),
                const SizedBox(width: Space.s16),
                for (var i = _free; i < _free + _waited; i++) box(i),
              ],
            ),
            const SizedBox(height: Space.s8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(child: Text(l10n.splitsLimitFree, style: small)),
                Flexible(
                  child: Text(
                    l10n.splitsLimitWait,
                    style: small,
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Box extends CustomPainter {
  const _Box({
    required this.fill,
    required this.striped,
    required this.ink,
    required this.edge,
  });

  final bool fill;
  final bool striped;
  final Color ink;
  final Color edge;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(Space.s8),
    );
    if (fill) {
      canvas.drawRRect(shape, Paint()..color = ink);
      return;
    }
    if (striped) {
      canvas
        ..save()
        ..clipRRect(shape);
      final stripe = Paint()
        ..color = ink
        ..strokeWidth = Space.s4;
      for (var x = -size.height; x < size.width; x += Space.s12) {
        canvas.drawLine(
          Offset(x, size.height),
          Offset(x + size.height, 0),
          stripe,
        );
      }
      canvas.restore();
    }
    canvas.drawRRect(
      shape,
      Paint()
        ..color = striped ? ink : edge
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_Box old) =>
      old.fill != fill ||
      old.striped != striped ||
      old.ink != ink ||
      old.edge != edge;
}
