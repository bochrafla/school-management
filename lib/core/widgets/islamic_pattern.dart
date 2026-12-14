import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Subtle eight-pointed-star (khatam) lattice, drawn with thin lines so it stays calm.
/// Used behind headers at low opacity; never behind body text.
class IslamicPatternPainter extends CustomPainter {
  const IslamicPatternPainter({required this.color, this.cell = 64, this.strokeWidth = 0.8});

  final Color color;
  final double cell;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    for (var row = 0, y = 0.0; y < size.height + cell; row++, y += cell / 2) {
      final shift = row.isOdd ? cell / 2 : 0.0;
      for (var x = shift; x < size.width + cell; x += cell) {
        _star(canvas, paint, Offset(x, y), cell * 0.30);
      }
    }
  }

  /// Two overlapping squares (0 and 45 degrees) = the classic 8-pointed star.
  void _star(Canvas canvas, Paint paint, Offset c, double r) {
    for (final rotation in const [math.pi / 4, 0.0]) {
      final path = Path();
      for (var i = 0; i < 4; i++) {
        final a = rotation + i * math.pi / 2;
        final p = c + Offset(math.cos(a), math.sin(a)) * r; // equal circumradius => regular star
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      path.close();
      canvas.drawPath(path, paint);
    }
    canvas.drawCircle(c, r * 0.28, paint);
  }

  @override
  bool shouldRepaint(IslamicPatternPainter old) =>
      old.color != color || old.cell != cell || old.strokeWidth != strokeWidth;
}

/// Pattern clipped to its parent, ready to be used as a `Stack` background.
class IslamicPattern extends StatelessWidget {
  const IslamicPattern({super.key, required this.color, this.cell = 64});
  final Color color;
  final double cell;

  @override
  Widget build(BuildContext context) => Positioned.fill(
        child: ClipRect(
          child: CustomPaint(painter: IslamicPatternPainter(color: color, cell: cell)),
        ),
      );
}
