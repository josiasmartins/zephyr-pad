import 'dart:typed_data';

import 'package:flutter/services.dart';

/// Logical button ids (independent of the wire format).
abstract final class Btn {
  static const a = 0, b = 1, x = 2, y = 3, lb = 4, rb = 5;
  static const back = 6, start = 7, ls = 8, rs = 9, guide = 10;
}

/// Holds the gamepad state and emits a HID report on every change.
///
/// Two wire formats:
///  * xinput  - Xbox One S Bluetooth layout (16 bytes). Windows binds its native
///              XInput driver to it, so games see a regular Xbox controller.
///  * generic - 9 bytes, Linux/Android gamepad button order.
class PadController {
  PadController(this._send, {this.xinput = true})
      : _buf = Uint8List(xinput ? 16 : 9),
        _last = Uint8List(xinput ? 16 : 9);

  final void Function(Uint8List report) _send;
  final bool xinput;
  bool haptics = true;

  int _buttons = 0, _hat = 0;
  int _lx = 0, _ly = 0, _rx = 0, _ry = 0, _lt = 0, _rt = 0; // sticks -127..127, triggers 0..255
  int _dpad = 0; // bit0 up, bit1 right, bit2 down, bit3 left
  final Uint8List _buf;
  Uint8List _last;

  static const _hatTable = <int, int>{
    1: 1, 3: 2, 2: 3, 6: 4, 4: 5, 12: 6, 8: 7, 9: 8,
  };

  // logical button -> bit in the generic (Linux/Android) report
  static const _genericBit = {0: 0, 1: 1, 2: 3, 3: 4, 4: 6, 5: 7, 6: 10, 7: 11, 10: 12, 8: 13, 9: 14};

  // logical button -> bit in the Xbox One S Bluetooth report (guide has its own byte)
  static const _wireBit = {0: 0, 1: 1, 2: 3, 3: 4, 4: 6, 5: 7, 6: 10, 7: 11, 8: 13, 9: 14};

  void button(int bit, bool down) {
    final was = (_buttons >> bit) & 1 == 1;
    if (was == down) return;
    _buttons = down ? _buttons | (1 << bit) : _buttons & ~(1 << bit);
    if (down && haptics) HapticFeedback.selectionClick();
    _push();
  }

  void dpad(int mask) {
    if (mask == _dpad) return;
    if (mask != 0 && haptics) HapticFeedback.selectionClick();
    _dpad = mask;
    _hat = _hatTable[mask] ?? 0;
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
    _lt = (v.clamp(0.0, 1.0) * 255).round();
    _push();
  }

  void rightTrigger(double v) {
    _rt = (v.clamp(0.0, 1.0) * 255).round();
    _push();
  }

  /// Sends the neutral state (used on connect / leaving the screen).
  void reset() {
    _buttons = _hat = _dpad = 0;
    _lx = _ly = _rx = _ry = _lt = _rt = 0;
    _push(force: true);
  }

  static int _axis(double v) => (v.clamp(-1.0, 1.0) * 127).round();

  void _fill() {
    if (xinput) {
      final b = _buf;
      void u16(int i, int v) {
        b[i] = v & 0xFF;
        b[i + 1] = (v >> 8) & 0xFF;
      }

      int stick(int v) => 32768 + (v * 32767 / 127).round();
      u16(0, stick(_lx));
      u16(2, stick(_ly));
      u16(4, stick(_rx));
      u16(6, stick(_ry));
      u16(8, _lt * 1023 ~/ 255); // 10-bit triggers
      u16(10, _rt * 1023 ~/ 255);
      b[12] = _hat;
      // The Xbox One S report has unused slots (bits 2, 5, 8, 9, 12), so logical
      // buttons must go through the wire table. Verified against XInput on Windows.
      var bits = 0;
      _wireBit.forEach((logical, wire) {
        if ((_buttons >> logical) & 1 == 1) bits |= 1 << wire;
      });
      b[13] = bits & 0xFF; // A B . X Y . LB RB
      b[14] = (bits >> 8) & 0xFF; // . . View Menu . LS RS
      b[15] = (_buttons >> Btn.guide) & 1; // Xbox button
    } else {
      var bits = 0;
      _genericBit.forEach((logical, wire) {
        if ((_buttons >> logical) & 1 == 1) bits |= 1 << wire;
      });
      _buf[0] = bits & 0xFF;
      _buf[1] = (bits >> 8) & 0xFF;
      _buf[2] = _hat;
      _buf[3] = _lx & 0xFF;
      _buf[4] = _ly & 0xFF;
      _buf[5] = _rx & 0xFF;
      _buf[6] = _ry & 0xFF;
      _buf[7] = _lt;
      _buf[8] = _rt;
    }
  }

  void _push({bool force = false}) {
    _fill();
    if (!force) {
      var same = true;
      for (var i = 0; i < _buf.length; i++) {
        if (_buf[i] != _last[i]) {
          same = false;
          break;
        }
      }
      if (same) return;
    }
    _last = Uint8List.fromList(_buf);
    _send(_buf);
  }
}
