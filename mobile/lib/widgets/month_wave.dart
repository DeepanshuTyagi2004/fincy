import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app/theme/fincy_type.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/number_tokens.dart';
import '../app/theme/pigments.dart';
import '../app/theme/tokens.dart';

/// One payment of the wave: its day of the month, its size and its category.
@immutable
class WavePayment {
  const WavePayment({required this.day, required this.paise, this.pigment});

  final int day;
  final int paise;
  final Pigment? pigment;

  @override
  bool operator ==(Object other) =>
      other is WavePayment &&
      other.day == day &&
      other.paise == paise &&
      other.pigment == pigment;

  @override
  int get hashCode => Object.hash(day, paise, pigment);
}

/// The month as a wave (home option 1): one line per payment, in order, longer
/// for a bigger one on a compressed scale. Ink at rest; a picked day takes its
/// categories' colours. Tap or drag to pick a day; a screen reader steps
/// through the days.
///
/// Give it the screen's full width. A new [key] plays the entrance again.
///
/// `MonthWave(days: 31, today: 23, payments: lines, picked: day,
///   onPicked: pick, semanticsLabel: summary, dayLabel: sayDay)`
class MonthWave extends StatefulWidget {
  const MonthWave({
    super.key,
    required this.days,
    required this.today,
    required this.payments,
    required this.onPicked,
    required this.semanticsLabel,
    required this.dayLabel,
    this.picked,
    this.height = WaveTokens.height,
    this.inset = Space.screen,
  });

  /// Days in the month.
  final int days;

  /// The last day that can be picked.
  final int today;
  final List<WavePayment> payments;
  final int? picked;
  final ValueChanged<int> onPicked;

  /// The month in words.
  final String semanticsLabel;

  /// One day in words (`3 December, ₹940`).
  final String Function(int day) dayLabel;
  final double height;

  /// Empty room at each end.
  final double inset;

  @override
  State<MonthWave> createState() => _MonthWaveState();
}

class _MonthWaveState extends State<MonthWave> with TickerProviderStateMixin {
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: WaveTokens.entrance,
  );
  late final AnimationController _pick = AnimationController(
    vsync: this,
    duration: WaveTokens.pick,
    value: 1,
  );
  late int? _before = widget.picked;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _enter.value = 1;
    } else if (!_started) {
      _enter.forward();
    }
    _started = true;
  }

  @override
  void didUpdateWidget(MonthWave old) {
    super.didUpdateWidget(old);
    if (old.picked == widget.picked) return;
    _before = old.picked;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pick.value = 1;
    } else {
      _pick.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    _pick.dispose();
    super.dispose();
  }

  void _at(double x, double width) {
    final step = (width - widget.inset * 2) / widget.days;
    if (step <= 0) return;
    final day = ((x - widget.inset) / step).ceil().clamp(1, widget.today);
    if (day != widget.picked) widget.onPicked(day);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final picked = widget.picked;
    // From today, one step back is yesterday; nothing picked starts past it.
    final up = math.min(widget.today, (picked ?? widget.today) + 1);
    final down = math.max(1, (picked ?? widget.today + 1) - 1);
    return Semantics(
      slider: true,
      label: widget.semanticsLabel,
      // With nothing picked the slider rests on today.
      value: widget.dayLabel(picked ?? widget.today),
      increasedValue: widget.dayLabel(up),
      decreasedValue: widget.dayLabel(down),
      onIncrease: () => widget.onPicked(up),
      onDecrease: () => widget.onPicked(down),
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, box) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _at(d.localPosition.dx, box.maxWidth),
          onHorizontalDragStart: (d) => _at(d.localPosition.dx, box.maxWidth),
          onHorizontalDragUpdate: (d) => _at(d.localPosition.dx, box.maxWidth),
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size(box.maxWidth, widget.height),
              painter: _WavePainter(
                days: widget.days,
                today: widget.today,
                payments: widget.payments,
                picked: picked,
                before: _before,
                enter: _enter,
                pick: _pick,
                inset: widget.inset,
                ink: colors.text,
                faint: colors.faint,
                brightness: colors.brightness,
                page: colors.page,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter({
    required this.days,
    required this.today,
    required this.payments,
    required this.picked,
    required this.before,
    required this.enter,
    required this.pick,
    required this.inset,
    required this.ink,
    required this.faint,
    required this.brightness,
    required this.page,
  }) : super(repaint: Listenable.merge([enter, pick]));

  final int days;
  final int today;
  final List<WavePayment> payments;
  final int? picked;
  final int? before;
  final Animation<double> enter;
  final Animation<double> pick;
  final double inset;
  final Color ink;
  final Color faint;
  final Brightness brightness;
  final Color page;

  double _lift(int day, int? chosen) {
    if (chosen == null) return 1;
    final near = math.max(0.0, 1 - (day - chosen).abs() / WaveTokens.nearDays);
    return WaveTokens.restLift + near * WaveTokens.nearLift;
  }

  double _alpha(int day, int? chosen) =>
      chosen == null || day == chosen ? 1 : WaveTokens.dimmed;

  @override
  void paint(Canvas canvas, Size size) {
    final step = (size.width - inset * 2) / days;
    final mid = size.height / 2;
    final byDay = <int, List<WavePayment>>{};
    var top = 1;
    for (final payment in payments) {
      (byDay[payment.day] ??= []).add(payment);
      top = math.max(top, payment.paise);
    }

    // Quiet ticks carry the days with nothing in them, and the days to come.
    final quiet = Paint()
      ..color = faint
      ..strokeWidth = WaveTokens.tick
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < days * WaveTokens.ticksPerDay; i++) {
      final day = i ~/ WaveTokens.ticksPerDay + 1;
      if (day <= today && byDay.containsKey(day)) continue;
      final x = inset + (i + 1 / 2) * step / WaveTokens.ticksPerDay;
      canvas.drawLine(
        Offset(x, mid - WaveTokens.rest),
        Offset(x, mid + WaveTokens.rest),
        quiet,
      );
    }

    final line = Paint()
      ..strokeWidth = WaveTokens.line
      ..strokeCap = StrokeCap.round;
    final move = pick.value;
    for (final MapEntry(key: day, value: held) in byDay.entries) {
      for (final (i, payment) in held.indexed) {
        final at = day - 1 + (i + 1 / 2) / held.length;
        // Lines grow one after another, left to right.
        final grown =
            ((enter.value - at / days * (1 - WaveTokens.grow)) /
                    WaveTokens.grow)
                .clamp(0.0, 1.0);
        final length =
            WaveTokens.floor +
            WaveTokens.span *
                math.pow(math.max(0, payment.paise) / top, WaveTokens.power);
        final lift =
            _lift(day, before) +
            (_lift(day, picked) - _lift(day, before)) * move;
        final half = length * lift * grown * (mid - WaveTokens.margin);
        if (half <= 0) continue;
        final alpha =
            _alpha(day, before) +
            (_alpha(day, picked) - _alpha(day, before)) * move;
        final dye = day == picked
            ? payment.pigment?.tones(brightness, page).dye
            : null;
        line.color = (dye ?? ink).withValues(alpha: alpha);
        final x = inset + at * step;
        canvas.drawLine(Offset(x, mid - half), Offset(x, mid + half), line);
      }
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.picked != picked ||
      old.before != before ||
      old.days != days ||
      old.today != today ||
      old.ink != ink ||
      old.page != page ||
      !listEquals(old.payments, payments);
}

/// How wide a day label under the wave is.
double waveLabelWidth(
  BuildContext context,
  String text, {
  bool strong = false,
}) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: FincyType.s.copyWith(fontWeight: strong ? FontWeight.w600 : null),
    ),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}
