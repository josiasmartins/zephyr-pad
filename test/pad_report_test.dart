import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr_pad/hid/pad_state.dart';

void main() {
  // Expected wire bits come from reading Windows' XInput while sending each bit:
  // A0 B1 X3 Y4 LB6 RB7 View10 Menu11 LS13 RS14 (bits 2,5,8,9,12 are unused).
  test('xinput report puts each button on the bit Windows maps to it', () {
    final expected = {
      Btn.a: 0, Btn.b: 1, Btn.x: 3, Btn.y: 4, Btn.lb: 6, Btn.rb: 7,
      Btn.back: 10, Btn.start: 11, Btn.ls: 13, Btn.rs: 14,
    };
    expected.forEach((btn, wire) {
      Uint8List? last;
      final pad = PadController((r) => last = Uint8List.fromList(r))..haptics = false;
      pad.button(btn, true);
      final bits = last![13] | (last![14] << 8);
      expect(bits, 1 << wire, reason: 'logical button $btn');
    });
  });

  test('guide uses its own byte', () {
    Uint8List? last;
    final pad = PadController((r) => last = Uint8List.fromList(r))..haptics = false;
    pad.button(Btn.guide, true);
    expect(last![15], 1);
    expect(last![13] | last![14], 0);
  });
}
