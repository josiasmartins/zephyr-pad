import 'package:material_ui/material_ui.dart';

import '../../theme.dart';

/// 8-way D-pad; mask bits: 1 up, 2 right, 4 down, 8 left.
class DPad extends StatefulWidget {
  const DPad({super.key, required this.onChanged});
  final ValueChanged<int> onChanged;

  @override
  State<DPad> createState() => _DPadState();
}

class _DPadState extends State<DPad> {
  final _mask = ValueNotifier<int>(0);
  int? _pointer;

  int _dir(Offset p, Size s) {
    final v = p - s.center(Offset.zero);
    final dist = v.distance;
    if (dist < s.width * 0.1) return 0;
    var m = 0;
    if (v.dy < -dist * 0.38) m |= 1;
    if (v.dx > dist * 0.38) m |= 2;
    if (v.dy > dist * 0.38) m |= 4;
    if (v.dx < -dist * 0.38) m |= 8;
    return m;
  }

  void _set(int m) {
    if (m == _mask.value) return;
    _mask.value = m;
    widget.onChanged(m);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        if (_pointer != null) return;
        _pointer = e.pointer;
        _set(_dir(e.localPosition, context.size!));
      },
      onPointerMove: (e) {
        if (e.pointer == _pointer) _set(_dir(e.localPosition, context.size!));
      },
      onPointerUp: (e) {
        if (e.pointer == _pointer) {
          _pointer = null;
          _set(0);
        }
      },
      onPointerCancel: (e) {
        if (e.pointer == _pointer) {
          _pointer = null;
          _set(0);
        }
      },
      child: RepaintBoundary(
        child: ValueListenableBuilder<int>(
          valueListenable: _mask,
          builder: (_, m, _) => CustomPaint(painter: _DPadPainter(m), size: Size.infinite),
        ),
      ),
    );
  }
}

class _DPadPainter extends CustomPainter {
  _DPadPainter(this.mask);
  final int mask;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final arm = size.width * 0.17; // half arm width
    final len = size.width * 0.46;
    final dirs = [const Offset(0, -1), const Offset(1, 0), const Offset(0, 1), const Offset(-1, 0)];
    for (var i = 0; i < 4; i++) {
      final on = (mask >> i) & 1 == 1;
      final d = dirs[i];
      final horizontal = d.dx != 0;
      final center = c + d * (len / 2 + arm * 0.25);
      final rect = Rect.fromCenter(
        center: center,
        width: horizontal ? len - arm * 0.5 : arm * 2,
        height: horizontal ? arm * 2 : len - arm * 0.5,
      );
      final rr = RRect.fromRectAndRadius(rect, Radius.circular(arm * 0.55));
      if (on) {
        canvas.drawRRect(
          rr,
          Paint()
            ..color = Z.cyan.withValues(alpha: 0.4)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
        );
      }
      canvas.drawRRect(
        rr,
        Paint()
          ..color = on ? Z.cyan : const Color(0xFF18223C),
      );
      canvas.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = on ? Z.cyan : Z.stroke,
      );
      // chevron
      final tip = center + d * (arm * 0.2);
      final perp = Offset(-d.dy, d.dx);
      final path = Path()
        ..moveTo(tip.dx + perp.dx * arm * 0.55 - d.dx * arm * 0.25, tip.dy + perp.dy * arm * 0.55 - d.dy * arm * 0.25)
        ..lineTo(tip.dx + d.dx * arm * 0.3, tip.dy + d.dy * arm * 0.3)
        ..lineTo(tip.dx - perp.dx * arm * 0.55 - d.dx * arm * 0.25, tip.dy - perp.dy * arm * 0.55 - d.dy * arm * 0.25);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = on ? Colors.black : Z.muted,
      );
    }
    canvas.drawCircle(c, arm * 0.9, Paint()..color = const Color(0xFF111A30));
  }

  @override
  bool shouldRepaint(_DPadPainter o) => o.mask != mask;
}

