import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../hid/hid_service.dart';
import '../hid/pad_state.dart';
import '../theme.dart';
import 'widgets/analog_stick.dart';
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
      backgroundColor: Z.surface,
      constraints: const BoxConstraints(maxWidth: 420),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(widget.preview ? 'Layout preview' : (widget.service.hostName ?? 'Connected'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Haptic feedback'),
              value: pad.haptics,
              onChanged: (v) {
                pad.haptics = v;
                widget.service.setHaptics(v);
                set(() {});
              },
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                icon: Icon(widget.preview ? Icons.arrow_back : Icons.link_off),
                label: Text(widget.preview ? 'Back' : 'Disconnect'),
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
          ]),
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
            final stick = (h * 0.5).clamp(110.0, 210.0);
            final dpad = (h * 0.48).clamp(110.0, 200.0);
            final face = (h * 0.62).clamp(140.0, 250.0);
            Widget at(double cx, double cy, double size, Widget child) => Positioned(
                  left: cx - size / 2,
                  top: cy - size / 2,
                  width: size,
                  height: size,
                  child: child,
                );
            const sh = 46.0; // shoulder height
            return Stack(children: [
              // Shoulders
              Positioned(left: 0, top: 0, width: w * 0.2, height: sh,
                  child: PadButton(label: 'LT', onChanged: pad.leftTrigger)),
              Positioned(left: w * 0.2 + 8, top: 0, width: w * 0.15, height: sh,
                  child: PadButton(label: 'LB', onChanged: (v) => pad.button(Btn.lb, v))),
              Positioned(right: 0, top: 0, width: w * 0.2, height: sh,
                  child: PadButton(label: 'RT', onChanged: pad.rightTrigger)),
              Positioned(right: w * 0.2 + 8, top: 0, width: w * 0.15, height: sh,
                  child: PadButton(label: 'RB', onChanged: (v) => pad.button(Btn.rb, v))),
              // Center cluster
              Positioned(
                left: w / 2 - 70, top: 0, width: 140, height: sh,
                child: _StatusPill(service: widget.service, preview: widget.preview, onTap: _menu),
              ),
              Positioned(
                left: w / 2 - 75, top: h * 0.3, width: 150, height: 46,
                child: Row(children: [
                  Expanded(child: PadButton(icon: Icons.layers_outlined, radius: 23,
                      onChanged: (v) => pad.button(Btn.back, v))),
                  const SizedBox(width: 8),
                  Expanded(child: PadButton(icon: Icons.sports_esports, radius: 23, color: Z.violet,
                      onChanged: (v) => pad.button(Btn.guide, v))),
                  const SizedBox(width: 8),
                  Expanded(child: PadButton(icon: Icons.menu, radius: 23,
                      onChanged: (v) => pad.button(Btn.start, v))),
                ]),
              ),
              // Controls
              at(w * 0.17, h * 0.43, stick, AnalogStick(
                  onChanged: pad.leftStick, onClick: () => _click(Btn.ls))),
              at(w * 0.35, h * 0.7, dpad, DPad(onChanged: pad.dpad)),
              at(w * 0.83, h * 0.43, face, FaceButtons(pad: pad)),
              at(w * 0.65, h * 0.7, stick * 0.9, AnalogStick(
                  onChanged: pad.rightStick, onClick: () => _click(Btn.rs))),
            ]);
          }),
        ),
      ),
    );
  }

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
    final label = preview ? 'Preview' : (service.hostName ?? 'Connected');
    return GestureDetector(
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

