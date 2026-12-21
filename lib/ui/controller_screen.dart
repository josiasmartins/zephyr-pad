import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../hid/hid_service.dart';
import '../hid/pad_state.dart';
import '../theme.dart';
import 'trigger_calibration.dart';
import 'widgets/analog_stick.dart';
import 'widgets/analog_trigger.dart';
import 'widgets/dpad.dart';
import 'widgets/face_buttons.dart';
import 'widgets/pad_button.dart';

class ControllerScreen extends StatefulWidget {
  const ControllerScreen({super.key, required this.service, this.preview = false});
  final HidService service;
  final bool preview;

  @override
  State<ControllerScreen> createState() => _ControllerScreenState();
}

class _ControllerScreenState extends State<ControllerScreen> {
  late final PadController pad;

  @override
  void initState() {
    super.initState();
    pad = PadController(widget.service.sendReport, xinput: widget.service.xinput)..haptics = widget.service.haptics;
    SystemChrome.setPreferredOrientations(
        [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    widget.service.addListener(_onLink);
    if (!widget.preview) pad.reset();
  }

  void _onLink() {
    if (!widget.preview && widget.service.state != LinkState.connected && mounted) {
      Navigator.of(context).maybePop();
    }
  }

  @override
  void dispose() {
    widget.service.removeListener(_onLink);
    if (!widget.preview && widget.service.state == LinkState.connected) pad.reset();
    SystemChrome.setPreferredOrientations([]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _menu() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Z.surface,
      constraints: const BoxConstraints(maxWidth: 420),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(widget.preview ? 'Prévia do layout' : (widget.service.hostName ?? 'Conectado'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            SwitchListTile(
              key: const ValueKey('menu-haptics'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Vibração do toque'),
              value: pad.haptics,
              onChanged: (v) {
                pad.haptics = v;
                widget.service.setHaptics(v);
                set(() {});
              },
            ),
            SwitchListTile(
              key: const ValueKey('menu-rumble'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Vibração dos jogos'),
              subtitle: const Text('O jogo faz o celular vibrar (modo Windows)'),
              value: widget.service.rumble,
              onChanged: (v) {
                widget.service.setRumble(v);
                set(() {});
              },
            ),
            ListTile(
              key: const ValueKey('menu-calibrate'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Calibrar gatilhos'),
              subtitle: Text(widget.service.pressureReady
                  ? 'Seguem a pressão do toque'
                  : 'Seguem a posição do toque. Calibre para usar pressão'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                Navigator.pop(ctx);
                await showTriggerCalibration(context, widget.service);
                if (mounted) setState(() {});
              },
            ),
            SwitchListTile(
              key: const ValueKey('menu-floating'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Analógico flutuante'),
              subtitle: const Text('A base aparece onde você encosta o dedo'),
              value: widget.service.floatingSticks,
              onChanged: (v) {
                widget.service.setFloatingSticks(v);
                setState(() {});
                set(() {});
              },
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                key: const ValueKey('menu-disconnect'),
                icon: Icon(widget.preview ? Icons.arrow_back : Icons.link_off),
                label: Text(widget.preview ? 'Voltar' : 'Desconectar'),
                onPressed: () {
                  Navigator.pop(ctx);
                  if (widget.preview) {
                    Navigator.pop(context);
                  } else {
                    widget.service.disconnect();
                  }
                },
              ),
            ),
          ])),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: Z.bgGradient),
        child: SafeArea(
          minimum: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: LayoutBuilder(builder: (context, c) {
            final w = c.maxWidth, h = c.maxHeight;
            // Thumb-friendly layout: everything sits in one bottom row, where the thumbs rest.
            //   [ left stick ][ d-pad ] ........ [ right stick ][ A B X Y ]
            const sh = 46.0; // shoulder height
            const gap = 12.0, edge = 6.0;
            var ls = (h * 0.56).clamp(120.0, 230.0);
            var dp = (h * 0.44).clamp(105.0, 190.0);
            var rs = ls * 0.9;
            var fb = (h * 0.6).clamp(135.0, 240.0);
            final fit = ((w - 2 * edge - 3 * gap) / (ls + dp + rs + fb)).clamp(0.5, 1.0);
            ls *= fit; dp *= fit; rs *= fit; fb *= fit;
            final floating = widget.service.floatingSticks;
            // Stick touch regions: each half of the screen below the Back/Guide/Start row.
            // The d-pad and face buttons sit on top and keep their own touches.
            final regionTop = sh + 12 + 46 + 6;
            // right stick region: from mid-screen to just left of the face buttons (never narrower than the stick)
            final rRegionRight = w - edge - fb - gap;
            final midLeft = w / 2 + 8;
            final rRegionLeft = floating
                ? (midLeft < rRegionRight - rs ? midLeft : rRegionRight - rs)
                : rRegionRight - rs;
            final regionH = floating ? h - regionTop : null;
            Widget region({required double left, required double width, required double base,
                    required double homeDx, required Widget Function(double h) child}) {
              final rh = regionH ?? base;
              return Positioned(left: left, bottom: 0, width: width, height: rh, child: child(rh));
            }
            Widget bottom({double? left, double? right, required double size, required Widget child}) =>
                Positioned(left: left, right: right, bottom: 0, width: size, height: size, child: child);
            return Stack(children: [
              // Shoulders
              Positioned(left: 0, top: 0, width: w * 0.2, height: sh,
                  child: _trigger('LT', pad.leftTrigger, const ValueKey('trigger-lt'))),
              Positioned(left: w * 0.2 + 8, top: 0, width: w * 0.15, height: sh,
                  child: PadButton(key: const ValueKey('btn-lb'), label: 'LB', onChanged: (v) => pad.button(Btn.lb, v))),
              Positioned(right: 0, top: 0, width: w * 0.2, height: sh,
                  child: _trigger('RT', pad.rightTrigger, const ValueKey('trigger-rt'))),
              Positioned(right: w * 0.2 + 8, top: 0, width: w * 0.15, height: sh,
                  child: PadButton(key: const ValueKey('btn-rb'), label: 'RB', onChanged: (v) => pad.button(Btn.rb, v))),
              // Center cluster
              Positioned(
                left: w / 2 - 70, top: 0, width: 140, height: sh,
                child: _StatusPill(service: widget.service, preview: widget.preview, onTap: _menu),
              ),
              Positioned(
                left: w / 2 - 125, top: sh + 12, width: 250, height: 46,
                child: Row(children: [
                  Expanded(child: PadButton(key: const ValueKey('btn-l3'), label: 'L3', radius: 23,
                      onChanged: (v) => pad.button(Btn.ls, v))),
                  const SizedBox(width: 8),
                  Expanded(child: PadButton(key: const ValueKey('btn-back'), icon: Icons.layers_outlined, radius: 23,
                      onChanged: (v) => pad.button(Btn.back, v))),
                  const SizedBox(width: 8),
                  Expanded(child: PadButton(key: const ValueKey('btn-guide'), icon: Icons.sports_esports, radius: 23, color: Z.violet,
                      onChanged: (v) => pad.button(Btn.guide, v))),
                  const SizedBox(width: 8),
                  Expanded(child: PadButton(key: const ValueKey('btn-start'), icon: Icons.menu, radius: 23,
                      onChanged: (v) => pad.button(Btn.start, v))),
                  const SizedBox(width: 8),
                  Expanded(child: PadButton(key: const ValueKey('btn-r3'), label: 'R3', radius: 23,
                      onChanged: (v) => pad.button(Btn.rs, v))),
                ]),
              ),
              // Controls
              region(left: edge, width: floating ? (w / 2 - 8 < rRegionLeft - 2 ? w / 2 - 8 : rRegionLeft - 2) - edge : ls, base: ls, homeDx: ls / 2,
                  child: (_) => AnalogStick(
                      key: const ValueKey('stick-left'), baseSize: ls, homeDx: ls / 2, floating: floating,
                      onChanged: pad.leftStick, onClick: () => _click(Btn.ls))),
              bottom(left: edge + ls + gap, size: dp, child: DPad(key: const ValueKey('dpad'), onChanged: pad.dpad)),
              bottom(right: edge, size: fb, child: FaceButtons(key: const ValueKey('face-buttons'), pad: pad)),
              region(left: rRegionLeft, width: rRegionRight - rRegionLeft,
                  base: rs, homeDx: rRegionRight - rRegionLeft - rs / 2,
                  child: (_) => AnalogStick(
                      key: const ValueKey('stick-right'), baseSize: rs, floating: floating,
                      homeDx: rRegionRight - rRegionLeft - rs / 2,
                      onChanged: pad.rightStick, onClick: () => _click(Btn.rs))),
            ]);
          }),
        ),
      ),
    );
  }

  Widget _trigger(String label, ValueChanged<double> onChanged, Key key) => AnalogTrigger(
        key: key,
        label: label,
        onChanged: onChanged,
        pressureLo: widget.service.pressureLo,
        pressureHi: widget.service.pressureHi,
        haptics: pad.haptics,
      );

  void _click(int bit) {
    pad.button(bit, true);
    Future.delayed(const Duration(milliseconds: 90), () => pad.button(bit, false));
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.service, required this.preview, required this.onTap});
  final HidService service;
  final bool preview;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = preview ? 'Prévia' : (service.hostName ?? 'Conectado');
    return GestureDetector(
      key: const ValueKey('status-pill'),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(23),
          color: Z.surface,
          border: Border.all(color: Z.stroke),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            width: 8, height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: preview ? Z.y : Z.a,
              boxShadow: [BoxShadow(color: (preview ? Z.y : Z.a).withValues(alpha: 0.7), blurRadius: 8)],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
        ]),
      ),
    );
  }
}

