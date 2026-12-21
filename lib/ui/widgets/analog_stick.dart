import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme.dart';

/// Single-pointer analog stick. Uses raw pointer events for minimum latency.
///
/// The widget fills its parent, which is the touch region. The visible base has
/// [baseSize] and rests at the bottom-centre of that region. When [floating] is
/// on, the base jumps to wherever the finger lands (kept inside the region), so
/// the thumb never has to find the stick.
class AnalogStick extends StatefulWidget {
  const AnalogStick({
    super.key,
    required this.baseSize,
    required this.homeDx,
    required this.onChanged,
    this.onClick,
    this.floating = true,
  });
  final double baseSize;
  /// X of the resting base centre, relative to the touch region's left edge.
  final double homeDx;
  final bool floating;
  final void Function(double x, double y) onChanged;
  final VoidCallback? onClick;

  @override
  State<AnalogStick> createState() => _AnalogStickState();
}

class _AnalogStickState extends State<AnalogStick> {
  final _thumb = ValueNotifier<Offset>(Offset.zero);
  final _active = ValueNotifier<bool>(false);
  final _base = ValueNotifier<Offset?>(null); // null = resting at home
  int? _pointer;
  DateTime _down = DateTime.now();
  double _maxMag = 0;
  bool _downOnHome = true;
  Offset _center = Offset.zero;

  double get _r => widget.baseSize / 2;
  Offset _home(Size s) => Offset(widget.homeDx, s.height - _r);

  Offset _clampCenter(Offset p, Size s) => Offset(
        p.dx.clamp(_r, math.max(_r, s.width - _r)).toDouble(),
        p.dy.clamp(_r, math.max(_r, s.height - _r)).toDouble(),
      );

  void _update(Offset local) {
    final travel = widget.baseSize * 0.31;
    var v = (local - _center) / travel;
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
    _base.value = null;
    widget.onChanged(0, 0);
    if (quick && _downOnHome) widget.onClick?.call();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final size = Size(c.maxWidth, c.maxHeight);
      return Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) {
          if (_pointer != null) return;
          _pointer = e.pointer;
          _down = DateTime.now();
          _maxMag = 0;
          final home = _home(size);
          if (widget.floating) {
            _downOnHome = (e.localPosition - home).distance <= _r;
            // Logic is anchored where the finger landed, so landing is always neutral;
            // only the drawn base is kept inside the region.
            _center = e.localPosition;
          } else {
            _downOnHome = true;
            _center = home;
          }
          _base.value = widget.floating ? _clampCenter(_center, size) : _center;
          _active.value = true;
          _update(e.localPosition);
        },
        onPointerMove: (e) {
          if (e.pointer == _pointer) _update(e.localPosition);
        },
        onPointerUp: (e) {
          if (e.pointer == _pointer) _release();
        },
        onPointerCancel: (e) {
          if (e.pointer == _pointer) _release();
        },
        child: RepaintBoundary(
          child: ListenableBuilder(
            listenable: Listenable.merge([_thumb, _active, _base]),
            builder: (_, _) => CustomPaint(
              size: size,
              painter: _StickPainter(
                thumb: _thumb.value,
                active: _active.value,
                center: _base.value ?? _home(size),
                radius: _r,
                showHint: widget.floating && !_active.value,
              ),
            ),
          ),
        ),
      );
    });
  }
}

class _StickPainter extends CustomPainter {
  _StickPainter({
    required this.thumb,
    required this.active,
    required this.center,
    required this.radius,
    required this.showHint,
  });
  final Offset thumb, center;
  final bool active, showHint;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final c = center;
    final r = radius;
    if (showHint) {
      // faint outline of the whole touch region, so players know they can start anywhere
      canvas.drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(r * 0.5)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0x0DFFFFFF),
      );
    }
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
  bool shouldRepaint(_StickPainter o) =>
      o.thumb != thumb || o.active != active || o.center != center || o.radius != radius;
}
