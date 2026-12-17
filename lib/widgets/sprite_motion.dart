import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'cog_spinner.dart' show cogAnimations;
import 'lobby_card.dart' show lobbyAnimations;

/// The sprite these motions move (pixel art, drawn crisp with no smoothing).
const spriteAsset = 'assets/sprites/hagurumon.png';

enum SpriteMove {
  /// Crouch, jump with a full turn, land with a small rebound; seamless loop.
  hop,

  /// Rolls along a floor line across the available width and wraps around.
  roll,
}

/// A looping sprite animation for loading / waiting states.
/// Repeats forever: tests set `lobbyAnimations` or `cogAnimations` to false. Respects the phone's
/// "remove animations" setting (then it stands still).
class SpriteMotion extends StatefulWidget {
  final SpriteMove move;

  /// Height of the sprite itself; the widget adds room for the jump / floor.
  final double size;

  final Duration period;

  /// A fixed frame (0..1) instead of animating: for screenshots.
  final double? frame;

  const SpriteMotion({super.key, this.move = SpriteMove.hop, this.size = 64, Duration? period, this.frame})
    : period = period ?? (move == SpriteMove.hop ? const Duration(milliseconds: 1700) : const Duration(seconds: 3));

  @override
  State<SpriteMotion> createState() => _SpriteMotionState();
}

class _SpriteMotionState extends State<SpriteMotion> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.period);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final run = widget.frame == null && cogAnimations && lobbyAnimations && !MediaQuery.disableAnimationsOf(context);
    if (run && !_c.isAnimating) _c.repeat();
    if (!run && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sprite = Image.asset(
      spriteAsset,
      width: widget.size,
      height: widget.size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.none,
      excludeFromSemantics: true,
    );
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        child: sprite,
        builder: (_, child) {
          final t = widget.frame ?? _c.value;
          return widget.move == SpriteMove.hop ? _hop(t, child!) : _roll(t, child!);
        },
      ),
    );
  }

  Widget _hop(double t, Widget sprite) {
    final s = widget.size;
    final p = hopPose(t);
    final jump = s * 0.9;
    return SizedBox(
      width: s * 1.6,
      height: s + jump + s * 0.2,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          // Shadow: shrinks and fades while in the air.
          Positioned(
            bottom: 0,
            child: Container(
              width: s * 1.1 * (1 - 0.5 * p.lift),
              height: s * 0.14,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45 * (1 - 0.6 * p.lift)),
                borderRadius: BorderRadius.circular(s),
              ),
            ),
          ),
          Positioned(
            bottom: s * 0.08 + p.lift * jump,
            child: Transform(
              alignment: Alignment.bottomCenter,
              transform: Matrix4.diagonal3Values(1 / p.squash, p.squash, 1),
              child: Transform.rotate(angle: p.turn, child: sprite),
            ),
          ),
        ],
      ),
    );
  }

  Widget _roll(double t, Widget sprite) {
    final s = widget.size;
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth.isFinite ? box.maxWidth : s * 6;
        // Travel from fully off the left edge to fully off the right edge.
        final x = -s + t * (w + s);
        final turn = (x + s) / (s / 2); // radians rolled = distance / radius
        return SizedBox(
          width: w,
          height: s * 1.15,
          child: ClipRect(
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(height: 2, color: Colors.white.withValues(alpha: 0.15)),
                ),
                Positioned(
                  left: x,
                  bottom: 2,
                  child: Transform.rotate(angle: turn, child: sprite),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Pose of the hop at [t] (0..1). lift 0..1 (share of the jump height), squash 1 = normal
/// (<1 flatter), turn in radians. t=0 and t=1 give the same pose, so the loop has no seam.
({double lift, double squash, double turn}) hopPose(double t) {
  double ease(double x) => x * x * (3 - 2 * x);
  if (t < .18) {
    final u = t / .18;
    return (lift: 0, squash: 1 - 0.16 * math.pow(math.sin(u * math.pi / 2), 2), turn: 0);
  }
  if (t < .78) {
    final u = (t - .18) / .6;
    return (lift: 4 * u * (1 - u), squash: 1 + 0.06 * math.sin(u * math.pi), turn: 2 * math.pi * ease(u));
  }
  final u = (t - .78) / .22;
  // Landing squash, a small rebound, then back to rest (= the pose at t=0).
  final settle = 0.16 * math.exp(-5 * u) * math.cos(u * 2.5 * math.pi) * (1 - u);
  return (lift: 0, squash: 1 - settle, turn: 0);
}
