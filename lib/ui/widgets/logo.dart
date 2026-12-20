import 'package:flutter/material.dart';

import '../../theme.dart';

/// Zephyr Pad mark: a gradient rounded square with three wind streaks.
/// [glyphOnly] paints just the streaks (used for the Android adaptive icon foreground).
class ZephyrLogoPainter extends CustomPainter {
  const ZephyrLogoPainter({this.glyphOnly = false, this.glyphScale = 1.0});
  final bool glyphOnly;
  final double glyphScale;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    if (!glyphOnly) {
      final rect = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(s * 0.28));
      canvas.drawRRect(rect, Paint()..shader = Z.accentGradient.createShader(Offset.zero & size));
      // soft highlight
      canvas.drawRRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.center,
            colors: [Colors.white.withValues(alpha: 0.22), Colors.white.withValues(alpha: 0)],
          ).createShader(Offset.zero & size),
      );
    }
    canvas.save();
    final c = s / 2;
    canvas.translate(c, c);
    canvas.scale(glyphScale);
    canvas.translate(-c, -c);

    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = s * 0.06
      ..color = const Color(0xFF0A0F1E);
    Offset o(double x, double y) => Offset(x * s, y * s);

    // top streak, curls up
    canvas.drawPath(
      Path()
        ..moveTo(o(0.22, 0.38).dx, o(0.22, 0.38).dy)
        ..lineTo(o(0.56, 0.38).dx, o(0.56, 0.38).dy)
        ..cubicTo(o(0.70, 0.38).dx, o(0.70, 0.38).dy, o(0.74, 0.22).dx, o(0.74, 0.22).dy,
            o(0.62, 0.22).dx, o(0.62, 0.22).dy),
      p,
    );
    // middle streak, longest
    canvas.drawPath(
      Path()
        ..moveTo(o(0.16, 0.51).dx, o(0.16, 0.51).dy)
        ..lineTo(o(0.76, 0.51).dx, o(0.76, 0.51).dy)
        ..cubicTo(o(0.88, 0.51).dx, o(0.88, 0.51).dy, o(0.88, 0.34).dx,
            o(0.88, 0.34).dy, o(0.78, 0.34).dx, o(0.78, 0.34).dy),
      p,
    );
    // bottom streak, curls down
    canvas.drawPath(
      Path()
        ..moveTo(o(0.26, 0.64).dx, o(0.26, 0.64).dy)
        ..lineTo(o(0.58, 0.64).dx, o(0.58, 0.64).dy)
        ..cubicTo(o(0.72, 0.64).dx, o(0.72, 0.64).dy, o(0.74, 0.80).dx, o(0.74, 0.80).dy,
            o(0.62, 0.80).dx, o(0.62, 0.80).dy),
      p,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(ZephyrLogoPainter o) => o.glyphOnly != glyphOnly || o.glyphScale != glyphScale;
}

class ZephyrLogo extends StatelessWidget {
  const ZephyrLogo({super.key, this.size = 56});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.28),
          boxShadow: [BoxShadow(color: Z.cyan.withValues(alpha: 0.35), blurRadius: size * 0.43)],
        ),
        child: CustomPaint(painter: const ZephyrLogoPainter()),
      );
}
