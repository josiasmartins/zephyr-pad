import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../theme.dart';

/// Zephyr Pad mark: a gradient gamepad on a deep navy tile.
/// [glyphOnly] paints just the gamepad (Android adaptive icon foreground).
class ZephyrLogoPainter extends CustomPainter {
  const ZephyrLogoPainter({this.glyphOnly = false, this.glyphScale = 1.0});
  final bool glyphOnly;
  final double glyphScale;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final full = Offset.zero & size;

    if (!glyphOnly) {
      final tile = RRect.fromRectAndRadius(full, Radius.circular(s * 0.26));
      canvas.drawRRect(
        tile,
        Paint()
          ..shader = ui.Gradient.radial(Offset(s * 0.3, s * 0.2), s * 1.1,
              const [Color(0xFF223059), Color(0xFF0C1226), Color(0xFF070A14)], const [0, 0.55, 1]),
      );
      canvas.drawRRect(
        tile.deflate(s * 0.004),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.008
          ..color = Colors.white.withValues(alpha: 0.10),
      );
    }

    canvas.save();
    final c = s / 2;
    canvas.translate(c, c);
    canvas.scale(glyphScale);
    canvas.translate(-c, -c);

    Offset o(double x, double y) => Offset(x * s, y * s);
    final b = Path()
      ..moveTo(o(0.30, 0.35).dx, o(0.30, 0.35).dy)
      ..lineTo(o(0.70, 0.35).dx, o(0.70, 0.35).dy)
      ..cubicTo(o(0.80, 0.35).dx, o(0.80, 0.35).dy, o(0.87, 0.44).dx, o(0.87, 0.44).dy, o(0.88, 0.58).dx, o(0.88, 0.58).dy)
      ..cubicTo(o(0.89, 0.70).dx, o(0.89, 0.70).dy, o(0.83, 0.75).dx, o(0.83, 0.75).dy, o(0.77, 0.73).dx, o(0.77, 0.73).dy)
      ..cubicTo(o(0.72, 0.71).dx, o(0.72, 0.71).dy, o(0.70, 0.64).dx, o(0.70, 0.64).dy, o(0.64, 0.60).dx, o(0.64, 0.60).dy)
      ..lineTo(o(0.36, 0.60).dx, o(0.36, 0.60).dy)
      ..cubicTo(o(0.30, 0.64).dx, o(0.30, 0.64).dy, o(0.28, 0.71).dx, o(0.28, 0.71).dy, o(0.23, 0.73).dx, o(0.23, 0.73).dy)
      ..cubicTo(o(0.17, 0.75).dx, o(0.17, 0.75).dy, o(0.11, 0.70).dx, o(0.11, 0.70).dy, o(0.12, 0.58).dx, o(0.12, 0.58).dy)
      ..cubicTo(o(0.13, 0.44).dx, o(0.13, 0.44).dy, o(0.20, 0.35).dx, o(0.20, 0.35).dy, o(0.30, 0.35).dx, o(0.30, 0.35).dy)
      ..close();

    // cut-outs: left stick, d-pad, buttons, right stick
    final cut = Path();
    cut.addOval(Rect.fromCircle(center: o(0.31, 0.475), radius: 0.050 * s));
    cut.addOval(Rect.fromCircle(center: o(0.55, 0.52), radius: 0.050 * s));
    // d-pad
    cut.addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o(0.425, 0.52), width: 0.105 * s, height: 0.032 * s), Radius.circular(0.01 * s)));
    cut.addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o(0.425, 0.52), width: 0.032 * s, height: 0.105 * s), Radius.circular(0.01 * s)));
    // face buttons
    final bc = o(0.69, 0.47);
    final d = 0.046 * s;
    for (final p in [Offset(0, -d), Offset(0, d), Offset(-d, 0), Offset(d, 0)]) {
      cut.addOval(Rect.fromCircle(center: bc + p, radius: 0.0235 * s));
    }
    final body = Path.combine(PathOperation.difference, b, cut);

    // glow
    canvas.drawPath(
      b,
      Paint()
        ..color = Z.cyan.withValues(alpha: 0.35)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.045),
    );
    // gradient body
    canvas.drawPath(
      body,
      Paint()
        ..shader = ui.Gradient.linear(o(0.12, 0.35), o(0.88, 0.75), const [Z.cyan, Z.violet]),
    );
    // top sheen
    canvas.drawPath(
      body,
      Paint()
        ..shader = ui.Gradient.linear(o(0.5, 0.35), o(0.5, 0.60),
            [Colors.white.withValues(alpha: 0.30), Colors.white.withValues(alpha: 0)]),
    );
    // stick rings inside the wells
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.008
      ..color = Z.cyan.withValues(alpha: 0.55);
    canvas.drawCircle(o(0.31, 0.475), 0.032 * s, ring);
    canvas.drawCircle(o(0.55, 0.52), 0.032 * s, ring);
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
          borderRadius: BorderRadius.circular(size * 0.26),
          boxShadow: [BoxShadow(color: Z.cyan.withValues(alpha: 0.30), blurRadius: size * 0.45)],
        ),
        child: CustomPaint(painter: const ZephyrLogoPainter()),
      );
}
