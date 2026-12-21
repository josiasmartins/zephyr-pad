import 'package:material_ui/material_ui.dart';

import '../../hid/pad_state.dart';
import '../../theme.dart';

/// A/B/X/Y diamond. Fingers can slide between buttons and press several at once.
class FaceButtons extends StatefulWidget {
  const FaceButtons({super.key, required this.pad});
  final PadController pad;

  @override
  State<FaceButtons> createState() => _FaceButtonsState();
}

class _FaceButtonsState extends State<FaceButtons> {
  static const _bits = [Btn.y, Btn.b, Btn.a, Btn.x]; // top, right, bottom, left
  static const _dirs = [Offset(0, -1), Offset(1, 0), Offset(0, 1), Offset(-1, 0)];
  final _mask = ValueNotifier<int>(0);
  final _hits = <int, int>{}; // pointer -> index

  int? _hit(Offset p, Size s) {
    final c = s.center(Offset.zero);
    final d = s.width * 0.3;
    int? best;
    var bestDist = s.width * 0.26;
    for (var i = 0; i < 4; i++) {
      final dist = (p - (c + _dirs[i] * d)).distance;
      if (dist < bestDist) {
        bestDist = dist;
        best = i;
      }
    }
    return best;
  }

  void _apply(int pointer, int? idx) {
    if (idx == null) {
      _hits.remove(pointer);
    } else {
      _hits[pointer] = idx;
    }
    var m = 0;
    for (final i in _hits.values) {
      m |= 1 << i;
    }
    final old = _mask.value;
    if (m == old) return;
    _mask.value = m;
    for (var i = 0; i < 4; i++) {
      final was = (old >> i) & 1, now = (m >> i) & 1;
      if (was != now) widget.pad.button(_bits[i], now == 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) => _apply(e.pointer, _hit(e.localPosition, context.size!)),
      onPointerMove: (e) => _apply(e.pointer, _hit(e.localPosition, context.size!)),
      onPointerUp: (e) => _apply(e.pointer, null),
      onPointerCancel: (e) => _apply(e.pointer, null),
      child: RepaintBoundary(
        child: ValueListenableBuilder<int>(
          valueListenable: _mask,
          builder: (_, m, _) => CustomPaint(painter: _FacePainter(m), size: Size.infinite),
        ),
      ),
    );
  }
}

class _FacePainter extends CustomPainter {
  _FacePainter(this.mask);
  final int mask;
  static const _labels = ['Y', 'B', 'A', 'X'];
  static const _colors = [Z.y, Z.b, Z.a, Z.x];
  static const _dirs = [Offset(0, -1), Offset(1, 0), Offset(0, 1), Offset(-1, 0)];

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final d = size.width * 0.3;
    final r = size.width * 0.17;
    for (var i = 0; i < 4; i++) {
      final p = c + _dirs[i] * d;
      final on = (mask >> i) & 1 == 1;
      final col = _colors[i];
      if (on) {
        canvas.drawCircle(
          p,
          r * 1.3,
          Paint()
            ..color = col.withValues(alpha: 0.45)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
        );
      }
      canvas.drawCircle(
        p,
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.3, -0.4),
            colors: on
                ? [col, col.withValues(alpha: 0.75)]
                : const [Color(0xFF222E4E), Color(0xFF111A30)],
          ).createShader(Rect.fromCircle(center: p, radius: r)),
      );
      canvas.drawCircle(
        p,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = on ? col : col.withValues(alpha: 0.55),
      );
      final tp = TextPainter(
        text: TextSpan(
          text: _labels[i],
          style: TextStyle(
            fontSize: r * 0.95,
            fontWeight: FontWeight.w900,
            color: on ? Colors.black : col,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, p - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(_FacePainter o) => o.mask != mask;
}
