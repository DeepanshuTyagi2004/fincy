import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/catch_up.dart';
import '../app/providers.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_motion.dart';
import '../app/theme/frame_tokens.dart';
import '../app/theme/refresh_tokens.dart';
import '../app/theme/tokens.dart';
import 'fincy_wave.dart';

/// The compact pill under the status bar (#126): a small wave and one line of
/// text. [pulsing] moves the wave (reads running); off it is still (nothing to
/// wait for). [shown] fades and slides it in and out. Reduced motion (or
/// [animate] off) shows and hides it at once and keeps the wave still.
class RefreshPill extends StatefulWidget {
  const RefreshPill({
    super.key,
    required this.text,
    required this.pulsing,
    this.shown = true,
    this.animate = true,
  });

  final String text;
  final bool pulsing;
  final bool shown;
  final bool animate;

  @override
  State<RefreshPill> createState() => _RefreshPillState();
}

class _RefreshPillState extends State<RefreshPill> {
  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final moving = widget.animate && !MediaQuery.disableAnimationsOf(context);
    final duration = moving ? FincyDurations.s : Duration.zero;
    return IgnorePointer(
      child: AnimatedSlide(
        offset: widget.shown
            ? Offset.zero
            : const Offset(0, -RefreshTokens.pillSlide),
        duration: duration,
        curve: FincyCurves.standard,
        child: AnimatedOpacity(
          opacity: widget.shown ? 1 : 0,
          duration: duration,
          child: Semantics(
            liveRegion: true,
            container: true,
            child: DecoratedBox(
              key: const ValueKey('refresh-pill'),
              decoration: BoxDecoration(
                color: colors.raised,
                borderRadius: BorderRadius.circular(Radii.pill),
                border: Border.all(color: colors.line),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.s16,
                  vertical: Space.s8,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FincyWave(
                      height: FrameTokens.pillWaveHeight,
                      bars: FrameTokens.pillWaveBars,
                      animate: widget.animate && widget.pulsing,
                    ),
                    const SizedBox(width: Space.s12),
                    Flexible(
                      child: Text(
                        widget.text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        softWrap: false,
                        style: Theme.of(
                          context,
                        ).textTheme.bodySmall?.copyWith(color: colors.text),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What the caller keeps of a pill on screen: tell it when the reads it
/// waits for have settled.
class RefreshPillHandle {
  RefreshPillHandle._(this._settled);

  final ValueNotifier<bool> _settled;

  /// The reads have settled: the pill goes at once if no read is going, and
  /// otherwise when the last read ends.
  void settle() => _settled.value = true;
}

OverlayEntry? _current;

/// Shows the pill over the app, centred just under the status bar, above the
/// page and below any dialog opened later, leaving touches outside it alone.
/// A pill already up is replaced. With [working] it stays until the reads end
/// (a read going and then not, or [RefreshPillHandle.settle] with none going,
/// or [RefreshTokens.pillSafety]); otherwise it holds for
/// [RefreshTokens.pillDoneHold]. Returns null when there is no overlay.
RefreshPillHandle? showRefreshPill(
  BuildContext context, {
  required String text,
  required bool working,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return null;
  _drop();
  final settled = ValueNotifier<bool>(false);
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _RefreshPillHost(
      text: text,
      working: working,
      settled: settled,
      onGone: () {
        if (identical(_current, entry)) _drop();
      },
    ),
  );
  _current = entry;
  overlay.insert(entry);
  return RefreshPillHandle._(settled);
}

void _drop() {
  final old = _current;
  _current = null;
  if (old == null) return;
  old
    ..remove()
    ..dispose();
}

class _RefreshPillHost extends ConsumerStatefulWidget {
  const _RefreshPillHost({
    required this.text,
    required this.working,
    required this.settled,
    required this.onGone,
  });

  final String text;
  final bool working;
  final ValueNotifier<bool> settled;
  final VoidCallback onGone;

  @override
  ConsumerState<_RefreshPillHost> createState() => _RefreshPillHostState();
}

class _RefreshPillHostState extends ConsumerState<_RefreshPillHost> {
  bool _shown = false;
  bool _leaving = false;
  bool _sawReads = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(
      widget.working ? RefreshTokens.pillSafety : RefreshTokens.pillDoneHold,
      _leave,
    );
    widget.settled.addListener(_onSettled);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_leaving) setState(() => _shown = true);
    });
  }

  void _onSettled() {
    if (widget.working && !ref.read(readGoingProvider)) _leave();
  }

  void _leave() {
    if (_leaving) return;
    _leaving = true;
    final fade = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : FincyDurations.s;
    setState(() => _shown = false);
    _timer?.cancel();
    _timer = Timer(fade, widget.onGone);
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.settled.removeListener(_onSettled);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.working) {
      ref.listen<bool>(readGoingProvider, (_, going) {
        if (going) {
          _sawReads = true;
        } else if (_sawReads) {
          _leave();
        }
      });
    }
    return Positioned(
      top: MediaQuery.paddingOf(context).top + Space.s8,
      left: Space.s16,
      right: Space.s16,
      child: Align(
        alignment: Alignment.topCenter,
        child: RefreshPill(
          text: widget.text,
          pulsing: widget.working,
          shown: _shown,
          animate: ref.watch(ambientMotionProvider),
        ),
      ),
    );
  }
}
