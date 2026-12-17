import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';

/// One icon language for the tools (arena / neon looks): single-weight line
/// drawings on a 24-unit grid, modelled on the prize calculator's bill.
enum Glyph { gauge, life, die, coin, tree, one, scissors, rock, paper, bill, book }

class LineIcon extends StatelessWidget {
  final Glyph glyph;
  final double size;
  final Color? color;

  /// Neon: a soft glow under the line.
  final bool glow;

  const LineIcon(this.glyph, {super.key, this.size = 26, this.color, this.glow = false});

  @override
  Widget build(BuildContext context) {
    final c = color ?? IconTheme.of(context).color ?? Z.text;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _GlyphPainter(glyph, c, glow)),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  final Glyph glyph;
  final Color color;
  final bool glow;
  const _GlyphPainter(this.glyph, this.color, this.glow);

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 24;
    canvas.scale(k);
    final path = glyphPath(glyph);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (glow) {
      canvas.drawPath(
        path,
        Paint()
          ..color = color
              .withValues(alpha: Looks.instance.light ? .3 : .55) // by day: a soft coloured shadow
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2),
      );
    }
    canvas.drawPath(path, stroke);
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.glyph != glyph || old.color != color || old.glow != glow;
}

Path glyphPath(Glyph g) {
  final p = Path();
  void line(double x1, double y1, double x2, double y2) => p
    ..moveTo(x1, y1)
    ..lineTo(x2, y2);
  void dot(double x, double y) => p.addOval(Rect.fromCircle(center: Offset(x, y), radius: .55));
  switch (g) {
    case Glyph.gauge:
      line(8, 3.5, 16, 3.5);
      line(8, 7.5, 16, 7.5);
      line(5, 12, 19, 12);
      line(8, 16.5, 16, 16.5);
      line(8, 20.5, 16, 20.5);
    case Glyph.life:
      p
        ..moveTo(12, 20)
        ..cubicTo(12, 20, 4.5, 15.4, 4.5, 9.8)
        ..cubicTo(4.5, 5.6, 9.6, 4.4, 12, 7.3)
        ..cubicTo(14.4, 4.4, 19.5, 5.6, 19.5, 9.8)
        ..cubicTo(19.5, 15.4, 12, 20, 12, 20)
        ..close()
        ..moveTo(8.5, 11.5)
        ..lineTo(10.5, 11.5)
        ..lineTo(11.5, 9.5)
        ..lineTo(13, 13.5)
        ..lineTo(14, 11.5)
        ..lineTo(15.5, 11.5);
    case Glyph.die:
      p.addRRect(RRect.fromLTRBR(4, 4, 20, 20, const Radius.circular(3.5)));
      for (final (x, y) in [(8.6, 8.6), (15.4, 8.6), (12.0, 12.0), (8.6, 15.4), (15.4, 15.4)]) {
        dot(x, y);
      }
    case Glyph.coin:
      p
        ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 8.5))
        ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 5.6))
        ..moveTo(12, 9.2)
        ..lineTo(10, 11.8)
        ..lineTo(11.2, 11.8)
        ..lineTo(9.7, 13.8)
        ..lineTo(14.3, 13.8)
        ..lineTo(12.8, 11.8)
        ..lineTo(14, 11.8)
        ..close();
    case Glyph.tree:
      p
        ..moveTo(12, 3)
        ..lineTo(7, 9.5)
        ..lineTo(10, 9.5)
        ..lineTo(6.5, 15)
        ..lineTo(17.5, 15)
        ..lineTo(14, 9.5)
        ..lineTo(17, 9.5)
        ..close();
      line(12, 15, 12, 20);
    case Glyph.one:
      p
        ..moveTo(10, 7)
        ..lineTo(13, 4.5)
        ..lineTo(13, 19.5);
      line(9, 19.5, 16, 19.5);
    case Glyph.scissors:
      p
        ..addOval(Rect.fromCircle(center: const Offset(6.5, 7), radius: 2.6))
        ..addOval(Rect.fromCircle(center: const Offset(6.5, 17), radius: 2.6));
      line(8.7, 8.4, 20, 16);
      line(8.7, 15.6, 20, 8);
    case Glyph.rock:
      // A rounded stone with a crack.
      p
        ..moveTo(5, 14)
        ..cubicTo(4, 9.5, 7.5, 5.5, 12, 5.5)
        ..cubicTo(17, 5.5, 20.5, 9, 19.5, 13.5)
        ..cubicTo(18.8, 17, 15.5, 18.8, 12, 18.8)
        ..cubicTo(8.4, 18.8, 5.6, 17, 5, 14)
        ..close()
        ..moveTo(10, 9)
        ..lineTo(12.5, 11.5)
        ..lineTo(11.5, 14);
    case Glyph.paper:
      p
        ..moveTo(6, 3.5)
        ..lineTo(14.5, 3.5)
        ..lineTo(18.5, 7.5)
        ..lineTo(18.5, 20.5)
        ..lineTo(6, 20.5)
        ..close()
        ..moveTo(14.5, 3.5)
        ..lineTo(14.5, 7.5)
        ..lineTo(18.5, 7.5);
      line(9, 12, 15.5, 12);
      line(9, 15.5, 15.5, 15.5);
    case Glyph.bill:
      p
        ..addRRect(RRect.fromLTRBR(2.5, 6, 19.5, 17, const Radius.circular(2.2)))
        ..addOval(Rect.fromCircle(center: const Offset(11, 11.5), radius: 2.4))
        ..moveTo(6, 19.5)
        ..lineTo(20.5, 19.5)
        ..arcToPoint(const Offset(22, 18), radius: const Radius.circular(1.5), clockwise: false)
        ..lineTo(22, 9);
      dot(5.5, 11.5);
      dot(16.5, 11.5);
    case Glyph.book:
      p
        ..moveTo(3.5, 5.5)
        ..cubicTo(6.3, 4.3, 9.1, 4.3, 12, 6.3)
        ..cubicTo(14.9, 4.3, 17.7, 4.3, 20.5, 5.5)
        ..lineTo(20.5, 18.5)
        ..cubicTo(17.7, 17.3, 14.9, 17.3, 12, 19.3)
        ..cubicTo(9.1, 17.3, 6.3, 17.3, 3.5, 18.5)
        ..close();
      line(12, 6.3, 12, 19.3);
  }
  return p;
}

/// A tool icon in its frame for the current look: a soft tinted tile (arena)
/// or a glowing outlined box (neon). [color] is the tool's colour role.
class IconTile extends StatelessWidget {
  final Glyph glyph;
  final Color color;
  final double size;
  const IconTile(this.glyph, {super.key, required this.color, this.size = 52});

  @override
  Widget build(BuildContext context) {
    final neon = Looks.instance.neon;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * .27),
        color: color.withValues(alpha: neon ? .06 : .15),
        border: neon ? Border.all(color: color.withValues(alpha: .85), width: 1.2) : null,
        boxShadow: neon ? [BoxShadow(color: color.withValues(alpha: .28), blurRadius: 14)] : null,
      ),
      child: LineIcon(glyph, size: size * .55, color: color, glow: neon),
    );
  }
}

/// A coin face drawn in the current look, used for the big coin and the
/// small ones in the history, so both always match.
class CoinDisc extends StatelessWidget {
  final bool heads;
  final double size;

  /// The big coin also shows the word under the symbol.
  final String? label;
  const CoinDisc({super.key, required this.heads, required this.size, this.label});

  @override
  Widget build(BuildContext context) {
    final neon = Looks.instance.neon;
    final glyph = heads ? Glyph.tree : Glyph.one;
    final symbol = size * (label == null ? .56 : .36);
    if (neon) {
      final c = heads ? Z.blue : Z.coral;
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          // By day the coin is solid paper, so the glow stays a halo around it.
          color: Looks.instance.light
              ? Color.alphaBlend(c.withValues(alpha: .06), Colors.white)
              : c.withValues(alpha: .05),
          border: Border.all(color: c, width: max(1.4, size / 90)),
          boxShadow: [
            BoxShadow(
              color: c.withValues(alpha: Looks.instance.light ? .3 : .4),
              blurRadius: size / 6,
            ),
          ],
        ),
        padding: EdgeInsets.all(size * .07),
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: c.withValues(alpha: .4), width: max(1, size / 160)),
          ),
          alignment: Alignment.center,
          child: _face(glyph, symbol, c, true),
        ),
      );
    }
    final colors = heads
        ? const [Color(0xFFFFE6A0), Color(0xFFE2AE3E), Color(0xFFA9781E)]
        : const [Color(0xFFF2F5F8), Color(0xFFB7C2CD), Color(0xFF7B8794)];
    final ink = heads ? const Color(0xFF6B4D10) : const Color(0xFF3B4652);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: .3), blurRadius: size / 9, offset: Offset(0, size / 18)),
        ],
      ),
      padding: EdgeInsets.all(size * .06),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: ink.withValues(alpha: .4), width: max(1, size / 70)),
        ),
        alignment: Alignment.center,
        child: _face(glyph, symbol, ink, false),
      ),
    );
  }

  Widget _face(Glyph glyph, double symbol, Color c, bool glow) {
    final icon = LineIcon(glyph, size: symbol, color: c, glow: glow);
    if (label == null) return icon;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon,
        SizedBox(height: size * .02),
        Text(
          label!,
          style: TextStyle(fontSize: size * .14, fontWeight: FontWeight.w700, color: c),
        ),
      ],
    );
  }
}
