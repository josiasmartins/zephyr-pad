import 'dart:typed_data';

/// Logical button ids (independent of the wire format).
abstract final class Btn {
  static const a = 0, b = 1, x = 2, y = 3, lb = 4, rb = 5;
  static const back = 6, start = 7, ls = 8, rs = 9, guide = 10;
}

/// Everything the pad reports at one instant.
///
/// Sticks are -127..127, triggers 0..255, [hat] is 0 (neutral) or 1..8 clockwise from up.
class PadSnapshot {
  const PadSnapshot({
    this.buttons = 0,
    this.hat = 0,
    this.lx = 0,
    this.ly = 0,
    this.rx = 0,
    this.ry = 0,
    this.lt = 0,
    this.rt = 0,
  });

  /// Bit mask indexed by [Btn].
  final int buttons;
  final int hat, lx, ly, rx, ry, lt, rt;

  bool isDown(int btn) => (buttons >> btn) & 1 == 1;
}

/// Turns a [PadSnapshot] into the bytes the host expects.
abstract final class ReportCodec {
  static const xboxLength = 16;
  static const genericLength = 9;

  /// 8-way d-pad mask (1 up, 2 right, 4 down, 8 left) -> HID hat value.
  static const hatByMask = <int, int>{1: 1, 3: 2, 2: 3, 6: 4, 4: 5, 12: 6, 8: 7, 9: 8};

  /// Logical button -> bit in the Xbox One S Bluetooth report. That report has unused
  /// slots (bits 2, 5, 8 and 9), so the order is not the logical one. Everything except
  /// Guide (bit 12, the Xbox button) was verified against Windows' XInput.
  static const xboxBit = {
    Btn.a: 0, Btn.b: 1, Btn.x: 3, Btn.y: 4, Btn.lb: 6, Btn.rb: 7,
    Btn.back: 10, Btn.start: 11, Btn.guide: 12, Btn.ls: 13, Btn.rs: 14,
  };

  /// The generic (Linux/Android) report uses the same button order.
  static const genericBit = xboxBit;

  /// Xbox One S layout, 16 bytes (the report ID is added by the Bluetooth stack).
  ///
  /// 0-7 LX LY RX RY (u16 LE, centre 32768) | 8-11 LT RT (10 bit) | 12 hat | 13-14 buttons | 15 unused.
  static Uint8List xbox(PadSnapshot s) {
    final b = Uint8List(xboxLength);
    void u16(int i, int v) {
      b[i] = v & 0xFF;
      b[i + 1] = (v >> 8) & 0xFF;
    }

    int stick(int v) => 32768 + (v * 32767 / 127).round();
    u16(0, stick(s.lx));
    u16(2, stick(s.ly));
    u16(4, stick(s.rx));
    u16(6, stick(s.ry));
    u16(8, s.lt * 1023 ~/ 255);
    u16(10, s.rt * 1023 ~/ 255);
    b[12] = s.hat;
    final bits = _map(s, xboxBit);
    b[13] = bits & 0xFF;
    b[14] = (bits >> 8) & 0xFF;
    return b;
  }

  /// Generic gamepad, 9 bytes: buttons u16 | hat | LX LY RX RY (int8) | LT RT (u8).
  static Uint8List generic(PadSnapshot s) {
    final bits = _map(s, genericBit);
    return Uint8List.fromList([
      bits & 0xFF,
      (bits >> 8) & 0xFF,
      s.hat,
      s.lx & 0xFF,
      s.ly & 0xFF,
      s.rx & 0xFF,
      s.ry & 0xFF,
      s.lt,
      s.rt,
    ]);
  }

  static int _map(PadSnapshot s, Map<int, int> table) {
    var bits = 0;
    table.forEach((logical, wire) {
      if (s.isDown(logical)) bits |= 1 << wire;
    });
    return bits;
  }
}
