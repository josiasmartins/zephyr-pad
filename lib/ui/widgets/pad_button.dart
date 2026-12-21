import 'package:material_ui/material_ui.dart';

import '../../theme.dart';

/// Rounded momentary button (shoulders, triggers, system buttons).
class PadButton extends StatefulWidget {
  const PadButton({
    super.key,
    required this.onChanged,
    this.label,
    this.icon,
    this.color = Z.cyan,
    this.radius = 14,
  });
  final ValueChanged<bool> onChanged;
  final String? label;
  final IconData? icon;
  final Color color;
  final double radius;

  @override
  State<PadButton> createState() => _PadButtonState();
}

class _PadButtonState extends State<PadButton> {
  final _pressed = ValueNotifier<bool>(false);
  final _pointers = <int>{};

  void _set() {
    final v = _pointers.isNotEmpty;
    if (v != _pressed.value) {
      _pressed.value = v;
      widget.onChanged(v);
    }
  }

  @override
  void dispose() {
    _pressed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        _pointers.add(e.pointer);
        _set();
      },
      onPointerUp: (e) {
        _pointers.remove(e.pointer);
        _set();
      },
      onPointerCancel: (e) {
        _pointers.remove(e.pointer);
        _set();
      },
      child: ValueListenableBuilder<bool>(
        valueListenable: _pressed,
        builder: (_, on, _) => AnimatedContainer(
          duration: const Duration(milliseconds: 70),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: on
                  ? [widget.color.withValues(alpha: 0.9), widget.color.withValues(alpha: 0.55)]
                  : const [Color(0xFF1C2742), Color(0xFF111A30)],
            ),
            border: Border.all(color: on ? widget.color : Z.stroke, width: 1.2),
            boxShadow: on ? [BoxShadow(color: widget.color.withValues(alpha: 0.45), blurRadius: 18)] : null,
          ),
          alignment: Alignment.center,
          child: widget.icon != null
              ? Icon(widget.icon, size: 20, color: on ? Colors.black : Z.muted)
              : Text(
                  widget.label ?? '',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                    fontSize: 15,
                    color: on ? Colors.black : Z.text,
                  ),
                ),
        ),
      ),
    );
  }
}
