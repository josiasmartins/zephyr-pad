
import 'package:flutter/services.dart';

import 'report_codec.dart';

export 'report_codec.dart' show Btn;

/// Holds the gamepad state and sends a HID report on every change.
///
/// Two wire formats (see [ReportCodec]): [xinput] is the Xbox One S layout, which
/// Windows binds to its native XInput driver; otherwise a generic gamepad.
class PadController {
  PadController(this._send, {this.xinput = true});

  final void Function(Uint8List report) _send;
  final bool xinput;
  bool haptics = true;

  int _buttons = 0, _hat = 0, _dpad = 0;
  int _lx = 0, _ly = 0, _rx = 0, _ry = 0, _lt = 0, _rt = 0;
  Uint8List? _last;

  void button(int bit, bool down) {
    final was = (_buttons >> bit) & 1 == 1;
    if (was == down) return;
    _buttons = down ? _buttons | (1 << bit) : _buttons & ~(1 << bit);
    if (down && haptics) HapticFeedback.selectionClick();
    _push();
  }

  /// [mask]: 1 up, 2 right, 4 down, 8 left (combine for diagonals).
  void dpad(int mask) {
    if (mask == _dpad) return;
    if (mask != 0 && haptics) HapticFeedback.selectionClick();
    _dpad = mask;
    _hat = ReportCodec.hatByMask[mask] ?? 0;
    _push();
  }

  void leftStick(double x, double y) {
    _lx = _axis(x);
    _ly = _axis(y);
    _push();
  }

  void rightStick(double x, double y) {
    _rx = _axis(x);
    _ry = _axis(y);
    _push();
  }

  /// [v] is 0..1 (analog depth of the trigger).
  void leftTrigger(double v) {
    _lt = _depth(v);
    _push();
  }

  void rightTrigger(double v) {
    _rt = _depth(v);
    _push();
  }

  /// Sends the neutral state (used on connect and when leaving the screen).
  void reset() {
    _buttons = _hat = _dpad = 0;
    _lx = _ly = _rx = _ry = _lt = _rt = 0;
    _push(force: true);
  }

  static int _axis(double v) => (v.clamp(-1.0, 1.0) * 127).round();
  static int _depth(double v) => (v.clamp(0.0, 1.0) * 255).round();

  PadSnapshot get _snapshot => PadSnapshot(
        buttons: _buttons, hat: _hat, lx: _lx, ly: _ly, rx: _rx, ry: _ry, lt: _lt, rt: _rt);

  void _push({bool force = false}) {
    final report = xinput ? ReportCodec.xbox(_snapshot) : ReportCodec.generic(_snapshot);
    if (!force && _last != null && _sameBytes(report, _last!)) return;
    _last = report;
    _send(report);
  }

  static bool _sameBytes(Uint8List a, Uint8List b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
