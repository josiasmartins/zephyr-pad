import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme.dart';

/// Normalised touch pressure (0..1) of a pointer event, or null if the device does not report it.
double? normalizedPressure(PointerEvent e) {
  final range = e.pressureMax - e.pressureMin;
  if (range <= 0) return null;
  return ((e.pressure - e.pressureMin) / range).clamp(0.0, 1.0);
}

/// Trigger with analog depth, shown as a fill that rises with the press.
///
/// * With a pressure calibration ([pressureLo]/[pressureHi]) the depth follows touch pressure.
/// * Without one, depth follows where the finger lands: top = light pull, bottom = full pull.
/// A haptic tick marks the half and full positions, like the stops of a real trigger.
class AnalogTrigger extends StatefulWidget {
  const AnalogTrigger({
    super.key,
    required this.label,
    required this.onChanged,
    this.pressureLo,
    this.pressureHi,
    this.haptics = true,
    this.color = Z.cyan,
  });
  final String label;
  final ValueChanged<double> onChanged;
  final double? pressureLo, pressureHi;
  final bool haptics;
  final Color color;

  bool get usePressure => pressureLo != null && pressureHi != null && pressureHi! - pressureLo! > 0.04;

  @override
  State<AnalogTrigger> createState() => _AnalogTriggerState();
}

class _AnalogTriggerState extends State<AnalogTrigger> {
  final _value = ValueNotifier<double>(0);
  int? _pointer;
  double _sent = 0;
  bool _halfTick = false, _fullTick = false;

  double _depth(PointerEvent e, Size size) {
    if (widget.usePressure) {
      final p = normalizedPressure(e);
      if (p != null) {
        final v = ((p - widget.pressureLo!) / (widget.pressureHi! - widget.pressureLo!)).clamp(0.0, 1.0);
        return math.max(0.12, math.pow(v, 0.85).toDouble());
      }
    }
    return (0.3 + 0.7 * (e.localPosition.dy / size.height)).clamp(0.3, 1.0);
  }

  void _set(double v, {bool force = false}) {
    // ignore sub-1% jitter so the radio is not flooded by noisy pressure readings
    if (!force && (v - _sent).abs() < 0.03 && v != 0 && v != 1) return;
    _sent = v;
    _value.value = v;
    widget.onChanged(v);
    if (widget.haptics) {
      if (v >= 0.5 && !_halfTick) {
        _halfTick = true;
        HapticFeedback.selectionClick();
      } else if (v < 0.4) {
        _halfTick = false;
      }
      if (v >= 0.97 && !_fullTick) {
        _fullTick = true;
        HapticFeedback.lightImpact();
      } else if (v < 0.9) {
        _fullTick = false;
      }
    }
  }

  void _release() {
    _pointer = null;
    _halfTick = _fullTick = false;
    _set(0, force: true);
  }

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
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
          _set(_depth(e, size), force: true);
        },
        onPointerMove: (e) {
          if (e.pointer == _pointer) _set(_depth(e, size));
        },
        onPointerUp: (e) {
          if (e.pointer == _pointer) _release();
        },
        onPointerCancel: (e) {
          if (e.pointer == _pointer) _release();
        },
        child: ValueListenableBuilder<double>(
          valueListenable: _value,
          builder: (_, v, __) => Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: v > 0 ? widget.color.withValues(alpha: 0.4 + 0.6 * v) : Z.stroke, width: 1.2),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF1C2742), Color(0xFF111A30)],
              ),
              boxShadow: v > 0.05 ? [BoxShadow(color: widget.color.withValues(alpha: 0.35 * v), blurRadius: 16)] : null,
            ),
            child: Stack(alignment: Alignment.center, children: [
              Align(
                alignment: Alignment.bottomCenter,
                child: FractionallySizedBox(
                  heightFactor: v,
                  widthFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [widget.color, widget.color.withValues(alpha: 0.55)],
                      ),
                    ),
                  ),
                ),
              ),
              Text(
                widget.label,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                  fontSize: 15,
                  color: v > 0.55 ? Colors.black : Z.text,
                ),
              ),
            ]),
          ),
        ),
      );
    });
  }
}
