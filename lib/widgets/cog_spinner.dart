import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// Tests set this to false: a forever-repeating animation never lets `pumpAndSettle` return.
bool cogAnimations = true;

/// Cogi, the app's gear mascot: the toothed ring turns, the face stays upright,
/// blinks now and then, and a small spark orbits the other way.
/// Use it as a loading / waiting indicator.
class CogSpinner extends StatefulWidget {
  final double size;

  /// One full turn of the ring.
  final Duration turn;

  /// A fixed frame (0..1 of the 4-turn cycle) instead of animating: for screenshots.
  final double? frame;

  const CogSpinner({super.key, this.size = 96, this.turn = const Duration(milliseconds: 2400), this.frame});

  @override
  State<CogSpinner> createState() => _CogSpinnerState();
}

class _CogSpinnerState extends State<CogSpinner> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.turn * 4);

  @override
  void initState() {
    super.initState();
    if (widget.frame == null && cogAnimations) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, _) => CustomPaint(
            painter: CogPainter(
              t: widget.frame ?? _c.value,
              body: Z.raised,
              rim: Z.blue,
              hub: Z.surface,
              eye: Z.text,
              pupil: Z.blue,
              spark: Z.amber,
            ),
          ),
        ),
      ),
    );
  }
}

/// Draws one frame of Cogi. [t] runs 0..1 over four turns of the ring.
class CogPainter extends CustomPainter {
  final double t;
  final Color body, rim, hub, eye, pupil, spark;

  const CogPainter({
    required this.t,
    required this.body,
    required this.rim,
    required this.hub,
    required this.eye,
    required this.pupil,
    required this.spark,
  });

  static const teeth = 9;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = size.center(Offset.zero);
    final turn = t * 4 * 2 * math.pi;

    // Soft glow behind the gear.
    canvas.drawCircle(
      c,
      s * 0.42,
      Paint()
        ..color = rim.withValues(alpha: 0.18)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.06),
    );

    // Toothed ring (turns).
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(turn);
    final gear = _gearPath(s);
    canvas.drawPath(gear, Paint()..color = body);
    canvas.drawPath(
      gear,
      Paint()
        ..color = rim
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.03
        ..strokeJoin = StrokeJoin.round,
    );
    // Bolts between hub and teeth, so the turning reads clearly.
    final bolt = Paint()..color = rim.withValues(alpha: 0.7);
    for (var i = 0; i < 3; i++) {
      final a = i * 2 * math.pi / 3 + math.pi / teeth;
      canvas.drawCircle(Offset(math.cos(a), math.sin(a)) * (s * 0.29), s * 0.022, bolt);
    }
    canvas.restore();

    // Hub with the face (stays upright, bobs a little).
    final bob = math.sin(t * 8 * 2 * math.pi) * s * 0.008;
    final hc = c + Offset(0, bob);
    canvas.drawCircle(hc, s * 0.215, Paint()..color = hub);
    canvas.drawCircle(
      hc,
      s * 0.215,
      Paint()
        ..color = rim
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.02,
    );

    // One big eye; blinks twice per cycle; the pupil looks around.
    final blink = _blink(t);
    final eyeRect = Rect.fromCenter(center: hc + Offset(0, -s * 0.02), width: s * 0.2, height: s * 0.17 * blink + 0.5);
    canvas.drawOval(eyeRect, Paint()..color = eye);
    if (blink > 0.3) {
      final look = t * 2 * 2 * math.pi;
      final p = eyeRect.center + Offset(math.cos(look) * s * 0.03, math.sin(look) * s * 0.018 * blink);
      canvas.save();
      canvas.clipPath(Path()..addOval(eyeRect));
      canvas.drawCircle(p, s * 0.048, Paint()..color = pupil);
      canvas.drawCircle(p + Offset(-s * 0.016, -s * 0.016), s * 0.013, Paint()..color = eye);
      canvas.restore();
    }

    // Small smile.
    canvas.drawArc(
      Rect.fromCenter(center: hc + Offset(0, s * 0.085), width: s * 0.08, height: s * 0.05),
      0.15 * math.pi,
      0.7 * math.pi,
      false,
      Paint()
        ..color = rim
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.016
        ..strokeCap = StrokeCap.round,
    );

    // Spark orbiting the other way.
    final sa = -t * 6 * 2 * math.pi;
    final sp = c + Offset(math.cos(sa), math.sin(sa)) * (s * 0.49);
    canvas.drawCircle(
      sp,
      s * 0.035,
      Paint()
        ..color = spark.withValues(alpha: 0.5)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.02),
    );
    canvas.drawCircle(sp, s * 0.018, Paint()..color = spark);
  }

  /// 1 = open, 0 = shut. Two quick blinks per cycle.
  static double _blink(double t) {
    for (final at in const [0.3, 0.8]) {
      final d = (t - at).abs();
      if (d < 0.02) return d / 0.02;
    }
    return 1;
  }

  /// Gear outline centred on the origin: a ring with [teeth] rounded, slightly tapered teeth.
  static Path _gearPath(double s) {
    final inner = s * 0.34, outer = s * 0.45;
    final step = 2 * math.pi / teeth;
    final path = Path();
    Offset at(double a, double r) => Offset(math.cos(a) * r, math.sin(a) * r);
    for (var i = 0; i < teeth; i++) {
      final a = i * step;
      final base0 = a - step * 0.24, base1 = a + step * 0.24;
      final top0 = a - step * 0.16, top1 = a + step * 0.16;
      final p0 = at(base0, inner);
      if (i == 0) {
        path.moveTo(p0.dx, p0.dy);
      } else {
        path.arcToPoint(p0, radius: Radius.circular(inner));
      }
      final t0 = at(top0, outer), t1 = at(top1, outer), p1 = at(base1, inner);
      path.lineTo(t0.dx, t0.dy);
      path.arcToPoint(t1, radius: Radius.circular(outer));
      path.lineTo(p1.dx, p1.dy);
    }
    path.arcToPoint(at(-step * 0.24, inner), radius: Radius.circular(inner));
    path.close();
    return path;
  }

  @override
  bool shouldRepaint(CogPainter old) =>
      old.t != t || old.body != body || old.rim != rim || old.hub != hub || old.eye != eye || old.spark != spark;
}
