import 'dart:typed_data';

/// XInput button masks, as `XINPUT_GAMEPAD` defines them.
abstract final class XB {
  static const dpadUp = 0x0001, dpadDown = 0x0002, dpadLeft = 0x0004, dpadRight = 0x0008;
  static const start = 0x0010, back = 0x0020, ls = 0x0040, rs = 0x0080;
  static const lb = 0x0100, rb = 0x0200;

  /// Only visible through XInputGetStateEx.
  static const guide = 0x0400;
  static const a = 0x1000, b = 0x2000, x = 0x4000, y = 0x8000;
}

/// What a game sees through XInput after Windows' `xinputhid` driver has read an
/// Xbox One S Bluetooth report.
///
/// The button table was measured on a real PC: the app sent each report bit in turn and
/// `XInputGetState` was read back. Guide (bit 12) is the Xbox button, hidden from plain XInput.
class XInputState {
  XInputState({
    required this.buttons,
    required this.lt,
    required this.rt,
    required this.lx,
    required this.ly,
    required this.rx,
    required this.ry,
  });

  static const _wireToXInput = {
    0: XB.a, 1: XB.b, 3: XB.x, 4: XB.y, 6: XB.lb, 7: XB.rb,
    10: XB.back, 11: XB.start, 12: XB.guide, 13: XB.ls, 14: XB.rs,
  };

  /// A 16-byte Xbox One S report -> XInput state.
  factory XInputState.decode(Uint8List r) {
    if (r.length != 16) throw ArgumentError('Xbox report must be 16 bytes, got ${r.length}');
    int u16(int i) => r[i] | (r[i + 1] << 8);
    // HID Y grows downwards, XInput Y grows upwards: xinputhid flips it.
    int axis(int i, {bool flip = false}) {
      final v = (u16(i) - 32768).clamp(-32768, 32767);
      return flip ? (v == -32768 ? 32767 : -v) : v;
    }

    final wire = r[13] | (r[14] << 8);
    var buttons = 0;
    _wireToXInput.forEach((bit, mask) {
      if ((wire >> bit) & 1 == 1) buttons |= mask;
    });
    // hat: 0 neutral, then clockwise from up
    const hat = {1: 0x1, 2: 0x9, 3: 0x8, 4: 0xA, 5: 0x2, 6: 0x6, 7: 0x4, 8: 0x5};
    buttons |= hat[r[12]] ?? 0;
    return XInputState(
      buttons: buttons,
      lt: u16(8) >> 2,
      rt: u16(10) >> 2,
      lx: axis(0),
      ly: axis(2, flip: true),
      rx: axis(4),
      ry: axis(6, flip: true),
    );
  }

  final int buttons;

  /// Triggers 0..255, sticks -32768..32767.
  final int lt, rt, lx, ly, rx, ry;

  bool has(int mask) => buttons & mask == mask;
  bool get idle => buttons == 0 && lt == 0 && rt == 0 && lx == 0 && ly == 0 && rx == 0 && ry == 0;

  @override
  String toString() =>
      'XInput(buttons=0x${buttons.toRadixString(16)} LT=$lt RT=$rt L=($lx,$ly) R=($rx,$ry))';
}

/// What an Android/Linux host sees in the 9-byte generic report.
class GenericState {
  GenericState(Uint8List r)
      : assert(r.length == 9, 'generic report must be 9 bytes, got ${r.length}'),
        buttons = r[0] | (r[1] << 8),
        hat = r[2],
        lx = r[3].toSigned(8),
        ly = r[4].toSigned(8),
        rx = r[5].toSigned(8),
        ry = r[6].toSigned(8),
        lt = r[7],
        rt = r[8];

  final int buttons, hat, lx, ly, rx, ry, lt, rt;
  bool isDown(int wireBit) => (buttons >> wireBit) & 1 == 1;
}
