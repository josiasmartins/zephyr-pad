//! The analog LT / RT triggers: by touch position, by touch pressure, and the haptic stops.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const calibrated = <String, Object>{'pressureLo': 0.1, 'pressureHi': 0.6};

  Offset topOf(Harness h, String k) => h.rectOf(k).topCenter + const Offset(0, 1);
  Offset bottomOf(Harness h, String k) => h.rectOf(k).bottomCenter - const Offset(0, 0.1);

  group('without a pressure sensor (position mode)', () {
    testWidgets('the top of the trigger is a light pull and the bottom is a full pull', (t) async {
      final h = await Harness.launch(t, size: landscape);
      await h.connect();

      var g = await h.touch(topOf(h, 'trigger-lt'));
      expect(h.xinput.lt, inInclusiveRange(70, 100), reason: 'light pull: ${h.xinput}');
      expect(h.xinput.rt, 0);
      await h.lift(g);
      expect(h.xinput.lt, 0);

      g = await h.touch(bottomOf(h, 'trigger-lt'));
      expect(h.xinput.lt, closeTo(255, 3), reason: 'full pull');
      await h.lift(g);
      expect(h.xinput.idle, isTrue);
    });

    testWidgets('sliding down the trigger pulls it further, sliding up eases off', (t) async {
      final h = await Harness.launch(t, size: landscape);
      await h.connect();
      final g = await h.touch(topOf(h, 'trigger-rt'));
      final light = h.xinput.rt;
      await h.drag(g, h.rectOf('trigger-rt').center);
      final mid = h.xinput.rt;
      await h.drag(g, bottomOf(h, 'trigger-rt'));
      final full = h.xinput.rt;
      expect(light, lessThan(mid));
      expect(mid, lessThan(full));
      expect(full, closeTo(255, 3));
      await h.drag(g, h.rectOf('trigger-rt').center);
      expect(h.xinput.rt, closeTo(mid, 6));
      await h.lift(g);
      expect(h.xinput.rt, 0);
    });

    testWidgets('LT and RT can be pulled together by different fingers', (t) async {
      final h = await Harness.launch(t, size: landscape);
      await h.connect();
      final l = await h.touch(bottomOf(h, 'trigger-lt'));
      final r = await h.touch(h.rectOf('trigger-rt').center);
      expect(h.xinput.lt, closeTo(255, 3));
      expect(h.xinput.rt, inInclusiveRange(150, 200));
      await h.lift(l);
      expect(h.xinput.lt, 0);
      expect(h.xinput.rt, greaterThan(100));
      await h.lift(r);
    });

    testWidgets('a second finger on a trigger that is already held is ignored', (t) async {
      final h = await Harness.launch(t, size: landscape);
      await h.connect();
      final one = await h.touch(topOf(h, 'trigger-lt'));
      final value = h.xinput.lt;
      final two = await h.touch(bottomOf(h, 'trigger-lt'));
      expect(h.xinput.lt, value);
      await h.lift(two);
      expect(h.xinput.lt, value, reason: 'the second finger leaving must not release the first');
      await h.lift(one);
      expect(h.xinput.lt, 0);
    });
  });

  group('with a calibrated pressure sensor', () {
    testWidgets('a light press is a light pull and a firm press is a full pull', (t) async {
      final h = await Harness.launch(t, prefs: calibrated, size: landscape);
      await h.connect();
      final at = h.centerOf('trigger-rt');
      final id = h.pointerDown(at, 0.1);
      expect(h.xinput.rt, inInclusiveRange(20, 45), reason: 'barely touching: ${h.xinput}');
      h.pointerMove(id, at, 0.35);
      expect(h.xinput.rt, inInclusiveRange(110, 170), reason: 'in the middle: ${h.xinput}');
      h.pointerMove(id, at, 0.6);
      expect(h.xinput.rt, 255, reason: 'firm press');
      h.pointerUp(id, at);
      expect(h.xinput.rt, 0);
    });

    testWidgets('position no longer matters once pressure is used', (t) async {
      final h = await Harness.launch(t, prefs: calibrated, size: landscape);
      await h.connect();
      final id = h.pointerDown(bottomOf(h, 'trigger-lt'), 0.1);
      expect(h.xinput.lt, lessThan(60), reason: 'the bottom edge with a light press is still light');
      h.pointerUp(id, bottomOf(h, 'trigger-lt'));
    });

    testWidgets('a screen that reports no pressure falls back to position', (t) async {
      final h = await Harness.launch(t, prefs: calibrated, size: landscape);
      await h.connect();
      final at = bottomOf(h, 'trigger-lt');
      final id = h.pointerDown(at, 0.0, sensor: false);
      expect(h.xinput.lt, closeTo(255, 3));
      h.pointerUp(id, at);
    });

    testWidgets('noise below 3% is not sent (keeps the radio quiet)', (t) async {
      final h = await Harness.launch(t, prefs: calibrated, size: landscape);
      await h.connect();
      final at = h.centerOf('trigger-rt');
      final id = h.pointerDown(at, 0.35);
      final n = h.bt.reports.length;
      for (final p in [0.351, 0.349, 0.352, 0.348]) {
        h.pointerMove(id, at, p);
      }
      expect(h.bt.reports.length, n);
      h.pointerUp(id, at);
    });
  });

  group('haptic stops', () {
    testWidgets('ticks at half and at full travel, once each', (t) async {
      final h = await Harness.launch(t, size: landscape);
      await h.connect();
      final base = h.haptics;
      final g = await h.touch(topOf(h, 'trigger-lt'));
      expect(h.haptics, base, reason: 'a light pull is below the first stop');
      await h.drag(g, h.rectOf('trigger-lt').center + const Offset(0, 6));
      expect(h.haptics, base + 1, reason: 'half way');
      await h.drag(g, bottomOf(h, 'trigger-lt'));
      expect(h.haptics, base + 2, reason: 'fully pulled');
      await h.drag(g, bottomOf(h, 'trigger-lt') - const Offset(1, 0));
      expect(h.haptics, base + 2, reason: 'no repeated ticks while held down');
      await h.lift(g);
    });

    testWidgets('no ticks when touch haptics are off', (t) async {
      final h = await Harness.launch(t, prefs: {'haptics': false}, size: landscape);
      await h.connect();
      final base = h.haptics;
      final g = await h.touch(bottomOf(h, 'trigger-lt'));
      await h.lift(g);
      expect(h.haptics, base);
    });
  });
}
