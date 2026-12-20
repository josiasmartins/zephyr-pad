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

    Rect r(double l, double tp, double rt, double b) => Rect.fromLTRB(l * s, tp * s, rt * s, b * s);
    RRect rr(double l, double tp, double rt, double b, double rad) =>
        RRect.fromRectAndRadius(r(l, tp, rt, b), Radius.circular(rad * s));

    // gamepad silhouette: centre bar + two grips
    var body = Path()..addRRect(rr(0.22, 0.36, 0.78, 0.62, 0.13));
    body = Path.combine(PathOperation.union, body, Path()..addRRect(rr(0.15, 0.44, 0.38, 0.76, 0.115)));
    body = Path.combine(PathOperation.union, body, Path()..addRRect(rr(0.62, 0.44, 0.85, 0.76, 0.115)));

    // cut-outs: d-pad on the left, four buttons on the right
    final cut = Path()
      ..addRRect(rr(0.285, 0.455, 0.395, 0.495, 0.012))
      ..addRRect(rr(0.320, 0.420, 0.360, 0.530, 0.012));
    final bc = Offset(0.675 * s, 0.475 * s);
    final d = 0.042 * s;
    for (final o in [Offset(0, -d), Offset(0, d), Offset(-d, 0), Offset(d, 0)]) {
      cut.addOval(Rect.fromCircle(center: bc + o, radius: 0.022 * s));
    }
    // centre button + analog stick hint
    cut.addOval(Rect.fromCircle(center: Offset(0.5 * s, 0.49 * s), radius: 0.02 * s));
    body = Path.combine(PathOperation.difference, body, cut);

    canvas.drawShadow(body, Colors.black.withValues(alpha: 0.35), s * 0.012, false);
    canvas.drawPath(body, Paint()..color = const Color(0xFF0A0F1E));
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
