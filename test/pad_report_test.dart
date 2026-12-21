import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr_pad/hid/report_codec.dart';

PadSnapshot down(int btn) => PadSnapshot(buttons: 1 << btn);
int xboxButtons(PadSnapshot s) {
  final r = ReportCodec.xbox(s);
  return r[13] | (r[14] << 8);
}

void main() {
  group('Xbox One S report', () {
    test('is 16 bytes and neutral when nothing is pressed', () {
      final r = ReportCodec.xbox(const PadSnapshot());
      expect(r.length, ReportCodec.xboxLength);
      expect(r.sublist(0, 8), [0, 128, 0, 128, 0, 128, 0, 128]); // sticks centred at 32768
      expect(r.sublist(8), List.filled(8, 0));
    });

    // Wire bits come from reading Windows' XInput while sending each bit:
    // A0 B1 X3 Y4 LB6 RB7 View10 Menu11 (Xbox 12) LS13 RS14; bits 2, 5, 8 and 9 are unused.
    test('every button lands on the bit Windows maps to it', () {
      const expected = {
        Btn.a: 0, Btn.b: 1, Btn.x: 3, Btn.y: 4, Btn.lb: 6, Btn.rb: 7,
        Btn.back: 10, Btn.start: 11, Btn.guide: 12, Btn.ls: 13, Btn.rs: 14,
      };
      expected.forEach((btn, wire) => expect(xboxButtons(down(btn)), 1 << wire, reason: 'button $btn'));
    });

    test('unused slots are never set', () {
      final all = xboxButtons(const PadSnapshot(buttons: 0x7FF));
      for (final unused in [2, 5, 8, 9, 15]) {
        expect((all >> unused) & 1, 0, reason: 'bit $unused');
      }
    });

    test('sticks span the full 16-bit range', () {
      final r = ReportCodec.xbox(const PadSnapshot(lx: 127, ly: -127, rx: -127, ry: 127));
      int u16(int i) => r[i] | (r[i + 1] << 8);
      expect(u16(0), 65535);
      expect(u16(2), 1);
      expect(u16(4), 1);
      expect(u16(6), 65535);
    });

    test('triggers are 10 bit', () {
      final r = ReportCodec.xbox(const PadSnapshot(lt: 255, rt: 128));
      expect(r[8] | (r[9] << 8), 1023);
      expect(r[10] | (r[11] << 8), 128 * 1023 ~/ 255);
    });

    test('d-pad masks map to the 8 hat values', () {
      expect(ReportCodec.hatByMask, {1: 1, 3: 2, 2: 3, 6: 4, 4: 5, 12: 6, 8: 7, 9: 8});
    });
  });

  group('generic report', () {
    test('is 9 bytes', () => expect(ReportCodec.generic(const PadSnapshot()).length, ReportCodec.genericLength));

    test('uses the same button order and plain int8 axes', () {
      final r = ReportCodec.generic(const PadSnapshot(buttons: 1 << Btn.x, lx: -127, ry: 90, lt: 200, rt: 5, hat: 3));
      expect(r[0] | (r[1] << 8), 1 << 3);
      expect(r[2], 3);
      expect(r[3], 0x81); // -127 as int8
      expect(r[6], 90);
      expect(r[7], 200);
      expect(r[8], 5);
    });
  });
}
