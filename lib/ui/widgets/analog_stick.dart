import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme.dart';

/// Single-pointer analog stick. Uses raw pointer events for minimum latency.
class AnalogStick extends StatefulWidget {
  const AnalogStick({super.key, required this.onChanged, this.onClick});
  final void Function(double x, double y) onChanged;
  final VoidCallback? onClick;

  @override
  State<AnalogStick> createState() => _AnalogStickState();
}

class _AnalogStickState extends State<AnalogStick> {
  final _thumb = ValueNotifier<Offset>(Offset.zero);
  final _active = ValueNotifier<bool>(false);
  int? _pointer;
  DateTime _down = DateTime.now();
  double _maxMag = 0;

  void _update(Offset local, Size size) {
    final c = size.center(Offset.zero);
    final travel = size.width * 0.31;
    var v = (local - c) / travel;
    if (v.distance > 1) v = v / v.distance;
    _maxMag = math.max(_maxMag, v.distance);
    _thumb.value = v;
    widget.onChanged(v.dx, v.dy);
  }

  void _release() {
    final quick = DateTime.now().difference(_down).inMilliseconds < 220 && _maxMag < 0.3;
    _pointer = null;
    _active.value = false;
    _thumb.value = Offset.zero;
    widget.onChanged(0, 0);
    if (quick) widget.onClick?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        if (_pointer != null) return;
        _pointer = e.pointer;
        _down = DateTime.now();
        _maxMag = 0;
        _active.value = true;
        _update(e.localPosition, context.size!);
      },
      onPointerMove: (e) {
        if (e.pointer == _pointer) _update(e.localPosition, context.size!);
      },
      onPointerUp: (e) {
        if (e.pointer == _pointer) _release();
      },
      onPointerCancel: (e) {
        if (e.pointer == _pointer) _release();
      },
      child: RepaintBoundary(
        child: ValueListenableBuilder2(
          a: _thumb,
          b: _active,
          builder: (_, t, act) => CustomPaint(painter: _StickPainter(t, act), size: Size.infinite),
        ),
      ),
    );
  }
}

class ValueListenableBuilder2<A, B> extends StatelessWidget {
  const ValueListenableBuilder2({super.key, required this.a, required this.b, required this.builder});
  final ValueNotifier<A> a;
  final ValueNotifier<B> b;
  final Widget Function(BuildContext, A, B) builder;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([a, b]),
        builder: (c, _) => builder(c, a.value, b.value),
      );
}

class _StickPainter extends CustomPainter {
  _StickPainter(this.thumb, this.active);
  final Offset thumb;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    canvas.drawCircle(
      c,
      r * 0.98,
      Paint()
        ..shader = const RadialGradient(colors: [Color(0xFF1A2440), Color(0xFF0C1222)])
            .createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawCircle(
      c,
      r * 0.98,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = active ? Z.cyan.withValues(alpha: 0.55) : Z.stroke,
    );
    canvas.drawCircle(
      c,
      r * 0.62,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0x12FFFFFF),
    );
    final p = c + thumb * (r * 0.62);
    final tr = r * 0.42;
    if (active) {
      canvas.drawCircle(
        p,
        tr * 1.35,
        Paint()
          ..color = Z.cyan.withValues(alpha: 0.28)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
      );
    }
    canvas.drawCircle(
      p,
      tr,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.4),
          colors: active
              ? const [Color(0xFF7BE9FF), Color(0xFF3A6FE0)]
              : const [Color(0xFF3A476B), Color(0xFF1B2540)],
        ).createShader(Rect.fromCircle(center: p, radius: tr)),
    );
    canvas.drawCircle(
      p,
      tr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0x33FFFFFF),
    );
  }

  @override
  bool shouldRepaint(_StickPainter o) => o.thumb != thumb || o.active != active;
}
