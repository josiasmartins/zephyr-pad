import 'package:material_ui/material_ui.dart';

import '../hid/hid_service.dart';
import '../theme.dart';
import 'widgets/analog_trigger.dart';

/// Learns how hard this phone reports a light and a firm press, so the triggers can follow pressure.
Future<void> showTriggerCalibration(BuildContext context, HidService service) {
  return showDialog<void>(
    context: context,
    builder: (_) => _CalibrationDialog(service: service),
  );
}

class _CalibrationDialog extends StatefulWidget {
  const _CalibrationDialog({required this.service});
  final HidService service;

  @override
  State<_CalibrationDialog> createState() => _CalibrationDialogState();
}

class _CalibrationDialogState extends State<_CalibrationDialog> {
  double? _lo, _hi, _now;
  bool _supported = true;

  void _sample(PointerEvent e) {
    final p = normalizedPressure(e);
    if (p == null) {
      setState(() => _supported = false);
      return;
    }
    setState(() {
      _now = p;
      _lo = _lo == null ? p : (p < _lo! ? p : _lo);
      _hi = _hi == null ? p : (p > _hi! ? p : _hi);
    });
  }

  bool get _usable => _lo != null && _hi != null && _hi! - _lo! > 0.04;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Z.surface,
      title: const Text('Calibrar gatilhos'),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text(
            'Encoste um dedo na área abaixo, primeiro de leve e depois apertando com força. '
            'O app aprende a faixa de pressão do seu celular.',
            style: TextStyle(color: Z.muted, fontSize: 13),
          ),
          const SizedBox(height: 12),
          Listener(
            key: const ValueKey('cal-area'),
            behavior: HitTestBehavior.opaque,
            onPointerDown: _sample,
            onPointerMove: _sample,
            child: Container(
              height: 110,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Z.cyan.withValues(alpha: 0.5)),
                color: const Color(0xFF0F1628),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(
                  width: 240,
                  child: LinearProgressIndicator(
                    value: _now ?? 0,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _supported
                      ? (_lo == null
                          ? 'Toque aqui'
                          : 'leve ${(_lo! * 100).round()}%  ·  forte ${(_hi! * 100).round()}%')
                      : 'Este aparelho não informa pressão',
                  style: const TextStyle(fontSize: 13),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            !_supported
                ? 'Sem sensor de pressão: os gatilhos usam a posição do toque (em cima = leve, embaixo = total).'
                : (_lo == null
                    ? ''
                    : (_usable
                        ? 'Faixa boa. Pode salvar.'
                        : 'Faixa pequena demais. Tente apertar mais forte, ou salve para usar a posição do toque.')),
            style: const TextStyle(color: Z.muted, fontSize: 12),
          ),
        ])),
      ),
      actions: [
        TextButton(
          key: const ValueKey('cal-position'),
          onPressed: () {
            widget.service.setPressureRange(null, null);
            Navigator.pop(context);
          },
          child: const Text('Usar posição do toque'),
        ),
        FilledButton(
          key: const ValueKey('cal-save'),
          onPressed: _usable
              ? () {
                  widget.service.setPressureRange(_lo, _hi);
                  Navigator.pop(context);
                }
              : null,
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}
