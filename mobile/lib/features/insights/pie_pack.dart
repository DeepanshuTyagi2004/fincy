import 'dart:math' as math;
import 'dart:ui';

import '../../app/theme/home_tokens.dart';

/// One pie of the category cluster: its centre and radius in the chart box.
typedef Pie = ({Offset centre, double radius});

/// The pies, the box they sit in and the scale they were drawn at: 1 at the
/// prototype's width ([InsightsTokens.pieDesignWidth]), less on a narrower
/// card or when the cluster had to shrink to fit. Dot sizes and ring offsets
/// are multiplied by [scale].
typedef PieLayout = ({List<Pie> pies, Size size, double scale});

/// One row of a pie's dot ring: the dot centres clockwise from 12 o'clock,
/// and how many of them (from the first) are lit.
typedef DotRow = ({List<Offset> dots, int lit});

/// Rounds of the relaxation: each pulls every pie a little toward the centre,
/// then pushes apart any two that are too close.
const _rounds = 900;
const _pull = .03;

/// Push-only rounds at the end, so no pull is left undoing a push.
const _settleRounds = 60;

/// Each try that does not fit shrinks the pies by this much: first their
/// share-based size, down to [_floor] of it, then the whole cluster (dots
/// and rings too), down to [_floor] of its first scale.
const _shrink = .96;
const _floor = .4;

/// Start positions: a spiral (radians between pies, and its two radii, at the
/// prototype's width).
const _startTurn = 2.4;
const _startX = 40.0;
const _startY = 34.0;

/// The shortest distance between two centres, so two pies that start in the
/// same place still get pushed apart.
const _nearest = .01;

/// How far a dot ring reaches past its pie's edge, at scale 1.
const _reach = InsightsTokens.pieRingOuter + InsightsTokens.pieDot;

/// Packs one pie per share (fractions of the month, in order) into [width]:
/// each radius follows the square root of its share, the outer dots of any
/// two pies keep [InsightsTokens.pieClearGap] between them, and the cluster
/// with its dot rings is centred in the box. The same shares and width give
/// the same layout every time.
PieLayout packPies(List<double> shares, double width) {
  final first = math.min(1.0, width / InsightsTokens.pieDesignWidth);
  final height = InsightsTokens.pieDesignHeight * first;
  var unit = first;
  var size = 1.0;
  while (true) {
    final pies = _relax(shares, size, unit, width, height);
    final box = _bounds(pies).inflate(_reach * unit);
    final fits = box.width <= width && box.height <= height;
    if (fits || unit * _shrink < first * _floor) {
      final chart = Size(width, math.max(height, box.height));
      final shift = chart.center(Offset.zero) - box.center;
      return (
        pies: [
          for (final p in pies) (centre: p.centre + shift, radius: p.radius),
        ],
        size: chart,
        scale: unit,
      );
    }
    if (size * _shrink >= _floor) {
      size *= _shrink;
    } else {
      unit *= _shrink;
    }
  }
}

/// The two dot rows around [pie] at [scale], lit clockwise to [share] (at
/// least one dot if any). Each row holds as many dots as fit with
/// [InsightsTokens.pieDotSpacing] diameters between neighbouring centres.
List<DotRow> pieRings(Pie pie, double share, double scale) {
  final spacing = 2 * InsightsTokens.pieDot * InsightsTokens.pieDotSpacing;
  return [
    for (final offset in [
      InsightsTokens.pieRingInner,
      InsightsTokens.pieRingOuter,
    ])
      _row(pie.centre, pie.radius + offset * scale, share, spacing * scale),
  ];
}

DotRow _row(Offset centre, double radius, double share, double spacing) {
  // Neighbours sit a chord apart: 2r sin(pi / n) must be at least [spacing].
  final count = (math.pi / math.asin(math.min(1.0, spacing / (2 * radius))))
      .floor();
  final lit = share > 0 ? math.max(1, (count * share).round()) : 0;
  return (
    dots: [
      for (var k = 0; k < count; k++)
        centre +
            Offset.fromDirection(k / count * 2 * math.pi - math.pi / 2, radius),
    ],
    lit: math.min(lit, count),
  );
}

List<Pie> _relax(
  List<double> shares,
  double size,
  double unit,
  double w,
  double h,
) {
  final rs = [
    for (final s in shares)
      math.max(
        InsightsTokens.pieMinRadius * unit,
        InsightsTokens.pieRadiusPerRoot * unit * size * math.sqrt(s),
      ),
  ];
  // Rings of both pies plus the clear gap, which stays the same at any scale.
  final gap = 2 * _reach * unit + InsightsTokens.pieClearGap;
  final cx = w / 2;
  final cy = h / 2;
  final xs = [
    for (var i = 0; i < rs.length; i++)
      cx + math.cos(i * _startTurn) * _startX * unit,
  ];
  final ys = [
    for (var i = 0; i < rs.length; i++)
      cy + math.sin(i * _startTurn) * _startY * unit,
  ];
  void push() {
    for (var i = 0; i < rs.length; i++) {
      for (var j = i + 1; j < rs.length; j++) {
        final dx = xs[j] - xs[i];
        final dy = ys[j] - ys[i];
        final d = math.max(_nearest, math.sqrt(dx * dx + dy * dy));
        final want = rs[i] + rs[j] + gap;
        if (d >= want) continue;
        final f = (want - d) / 2 / d;
        xs[i] -= dx * f;
        ys[i] -= dy * f;
        xs[j] += dx * f;
        ys[j] += dy * f;
      }
    }
  }

  for (var round = 0; round < _rounds; round++) {
    for (var i = 0; i < rs.length; i++) {
      xs[i] += (cx - xs[i]) * _pull;
      ys[i] += (cy - ys[i]) * _pull;
    }
    push();
  }
  for (var round = 0; round < _settleRounds; round++) {
    push();
  }
  return [
    for (var i = 0; i < rs.length; i++)
      (centre: Offset(xs[i], ys[i]), radius: rs[i]),
  ];
}

Rect _bounds(List<Pie> pies) => pies
    .map((p) => Rect.fromCircle(center: p.centre, radius: p.radius))
    .reduce((a, b) => a.expandToInclude(b));
