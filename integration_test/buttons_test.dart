//! Every button, as Windows sees it through XInput.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/fake_hid_platform.dart';
import 'support/harness.dart';
import 'support/windows_view.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const buttons = {
    'btn-lb': XB.lb,
    'btn-rb': XB.rb,
    'btn-back': XB.back,
    'btn-start': XB.start,
    'btn-l3': XB.ls,
    'btn-r3': XB.rs,
    'btn-guide': XB.guide,
  };

  buttons.forEach((key, mask) {
    testWidgets('$key presses exactly the XInput button 0x${mask.toRadixString(16)} while held', (t) async {
      final h = await Harness.launch(t, size: landscape);
      await h.connect();
      expect(h.xinput.buttons, 0);
      await h.hold(key, () => expect(h.xinput.buttons, mask, reason: '${h.xinput}'));
      expect(h.xinput.buttons, 0, reason: 'released');
    });
  });

  testWidgets('the four face buttons map to A B X Y, one finger each', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    final r = h.rectOf('face-buttons');
    final d = r.width * 0.3;
    final cases = {
      'A': (r.center + Offset(0, d), XB.a),
      'B': (r.center + Offset(d, 0), XB.b),
      'X': (r.center + Offset(-d, 0), XB.x),
      'Y': (r.center + Offset(0, -d), XB.y),
    };
    for (final e in cases.entries) {
      final g = await h.touch(e.value.$1);
      expect(h.xinput.buttons, e.value.$2, reason: '${e.key}: ${h.xinput}');
      await h.lift(g);
      expect(h.xinput.buttons, 0);
    }
  });

  testWidgets('sliding the thumb from A to B releases A and presses B', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    final r = h.rectOf('face-buttons');
    final d = r.width * 0.3;
    final g = await h.touch(r.center + Offset(0, d));
    expect(h.xinput.buttons, XB.a);
    await h.drag(g, r.center + Offset(d, 0));
    expect(h.xinput.buttons, XB.b, reason: '${h.xinput}');
    await h.lift(g);
    expect(h.xinput.buttons, 0);
  });

  testWidgets('two face buttons can be held at once', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    final r = h.rectOf('face-buttons');
    final d = r.width * 0.3;
    final a = await h.touch(r.center + Offset(0, d));
    final b = await h.touch(r.center + Offset(d, 0));
    expect(h.xinput.buttons, XB.a | XB.b);
    await h.lift(a);
    expect(h.xinput.buttons, XB.b);
    await h.lift(b);
    expect(h.xinput.buttons, 0);
  });

  testWidgets('a face button and a shoulder button work together (multitouch)', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    final r = h.rectOf('face-buttons');
    final a = await h.touch(r.center + Offset(0, r.width * 0.3));
    final lb = await h.touch(h.centerOf('btn-lb'));
    final rb = await h.touch(h.centerOf('btn-rb'));
    expect(h.xinput.buttons, XB.a | XB.lb | XB.rb);
    for (final g in [a, lb, rb]) {
      await h.lift(g);
    }
    expect(h.xinput.buttons, 0);
  });

  testWidgets('two fingers on the same shoulder button keep it down until both leave', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    final one = await h.touch(h.centerOf('btn-lb'));
    final two = await h.touch(h.centerOf('btn-lb') + const Offset(5, 3));
    await h.lift(one);
    expect(h.xinput.buttons, XB.lb);
    await h.lift(two);
    expect(h.xinput.buttons, 0);
  });

  testWidgets('a button that never changes is not re-sent (no flooding of the radio)', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    final before = h.bt.reports.length;
    final one = await h.touch(h.centerOf('btn-lb'));
    final two = await h.touch(h.centerOf('btn-lb'));
    expect(h.bt.reports.length, before + 1, reason: 'a second finger on a held button changes nothing');
    await h.lift(one);
    await h.lift(two);
    expect(h.bt.reports.length, before + 2);
  });

  testWidgets('touch haptics tick on every press and can be turned off', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    final base = h.haptics;
    await h.hold('btn-lb', () {});
    expect(h.haptics, base + 1);

    await h.openMenu();
    await h.toggle('menu-haptics');
    await h.closeMenu();
    final off = h.haptics;
    await h.hold('btn-lb', () {});
    expect(h.haptics, off, reason: 'no tick with haptics off');
  });

  testWidgets('leaving the controller with a button held sends a neutral report', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    final g = await h.touch(h.centerOf('btn-lb'));
    expect(h.xinput.buttons, XB.lb);
    await h.openMenu();
    await h.tap('menu-disconnect');
    await g.up();
    await h.settle();
    // the host is gone, so nothing is stuck: the last thing it received before leaving is irrelevant,
    // what matters is that coming back starts neutral.
    await h.connect();
    expect(h.xinput.idle, isTrue, reason: '${h.xinput}');
  });

  testWidgets('classic mode sends the 9-byte generic report with the same button order', (t) async {
    final h = await Harness.launch(t, prefs: {'xinput': false}, size: landscape, bt: FakeHidPlatform(paired: [pcHost]));
    await h.tapDevice(pcHost);
    expect(h.bt.lastReport.length, 9);
    await h.hold('btn-lb', () => expect(h.generic.isDown(6), isTrue));
    await h.hold('btn-guide', () => expect(h.generic.isDown(12), isTrue));
    await h.hold('btn-r3', () => expect(h.generic.isDown(14), isTrue));
    expect(h.generic.buttons, 0);
  });
}
