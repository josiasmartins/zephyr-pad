//! The two analog sticks: floating and fixed, deflection, L3 click and multitouch.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:zephyr_pad/ui/widgets/analog_stick.dart';

import 'support/harness.dart';
import 'support/windows_view.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  AnalogStick stick(Harness h, String k) => h.tester.widget<AnalogStick>(h.key(k));

  /// A spot in the touch region that is away from the D-pad and face buttons.
  Offset spot(Harness h, String k) => h.rectOf(k).topLeft + const Offset(40, 40);

  testWidgets('floating: the stick works from wherever the thumb lands', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    final from = spot(h, 'stick-left');
    final g = await h.touch(from);
    expect(h.xinput.lx, 0, reason: 'landing alone does not move it');
    await h.drag(g, from + const Offset(200, 0));
    expect(h.xinput.lx, 32767, reason: 'full right');
    expect(h.xinput.ly, 0);
    await h.lift(g);
    expect(h.xinput.idle, isTrue);
  });

  testWidgets('floating: up reads as XInput up and down as XInput down', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    final from = spot(h, 'stick-left') + const Offset(0, 100);
    final g = await h.touch(from);
    await h.drag(g, from + const Offset(0, -200));
    expect(h.xinput.ly, 32767, reason: 'pushing up');
    await h.drag(g, from + const Offset(0, 200));
    expect(h.xinput.ly, -32767, reason: 'pulling down');
    await h.lift(g);
  });

  testWidgets('deflection is proportional: half way is about half', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    final travel = stick(h, 'stick-left').baseSize * 0.31;
    final from = spot(h, 'stick-left');
    final g = await h.touch(from);
    await h.drag(g, from + Offset(travel / 2, 0));
    expect(h.xinput.lx, inInclusiveRange(15000, 17500), reason: '${h.xinput}');
    await h.lift(g);
  });

  testWidgets('a diagonal push is limited to the unit circle', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    final from = spot(h, 'stick-left') + const Offset(0, 80);
    final g = await h.touch(from);
    await h.drag(g, from + const Offset(300, -300));
    final mag = (h.xinput.lx * h.xinput.lx + h.xinput.ly * h.xinput.ly);
    expect(mag, lessThanOrEqualTo(32767 * 32767 * 1.02), reason: 'never beyond the unit circle (rounding aside)');
    expect(h.xinput.lx, greaterThan(20000));
    expect(h.xinput.ly, greaterThan(20000));
    await h.lift(g);
  });

  testWidgets('the right stick drives the right axes only', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    final from = spot(h, 'stick-right');
    final g = await h.touch(from);
    await h.drag(g, from + const Offset(-200, 0));
    expect(h.xinput.rx, -32767);
    expect(h.xinput.lx, 0);
    expect(h.xinput.lt + h.xinput.rt, 0);
    await h.lift(g);
    expect(h.xinput.idle, isTrue);
  });

  testWidgets('both sticks and a button at the same time', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    final l = spot(h, 'stick-left');
    final r = spot(h, 'stick-right');
    final gl = await h.touch(l);
    final gr = await h.touch(r);
    final gb = await h.touch(h.centerOf('btn-lb'));
    await h.drag(gl, l + const Offset(0, -200));
    await h.drag(gr, r + const Offset(200, 0));
    expect(h.xinput.ly, 32767);
    expect(h.xinput.rx, 32767);
    expect(h.xinput.buttons, XB.lb);
    for (final g in [gl, gr, gb]) {
      await h.lift(g);
    }
    expect(h.xinput.idle, isTrue);
  });

  testWidgets('fixed mode: the stick moves relative to its resting base', (t) async {
    final h = await Harness.launch(t, prefs: {'floatingSticks': false}, size: landscape);
    await h.connect();
    final base = h.rectOf('stick-left').center;
    final g = await h.touch(base);
    expect(h.xinput.lx, 0, reason: 'touching the centre of the base is neutral');
    await h.drag(g, base + const Offset(200, 0));
    expect(h.xinput.lx, 32767);
    await h.lift(g);
  });

  testWidgets('floating mode gives each stick a touch area wider than its base', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    expect(h.rectOf('stick-left').width, greaterThan(stick(h, 'stick-left').baseSize));
  });

  testWidgets('fixed mode shrinks the touch area to the base itself', (t) async {
    final h = await Harness.launch(t, prefs: {'floatingSticks': false}, size: landscape);
    await h.connect();
    expect(h.rectOf('stick-left').width, closeTo(stick(h, 'stick-left').baseSize, 0.5));
  });

  testWidgets('L3: a quick tap on the resting base clicks the left stick', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    final s = stick(h, 'stick-left');
    final r = h.rectOf('stick-left');
    final home = Offset(r.left + s.homeDx, r.bottom - s.baseSize / 2);
    final g = await h.touch(home);
    await h.lift(g);
    expect(h.bt.reports.any((b) => XInputState.decode(b).has(XB.ls)), isTrue, reason: 'L3 was pressed');
    await h.settle(300);
    expect(h.xinput.buttons & XB.ls, 0, reason: 'and released again');
  });

  testWidgets('R3: a quick tap on the right stick base clicks it', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    final s = stick(h, 'stick-right');
    final r = h.rectOf('stick-right');
    final home = Offset(r.left + s.homeDx, r.bottom - s.baseSize / 2);
    final g = await h.touch(home);
    await h.lift(g);
    expect(h.bt.reports.any((b) => XInputState.decode(b).has(XB.rs)), isTrue);
    await h.settle(300);
    expect(h.xinput.buttons & XB.rs, 0);
  });

  testWidgets('a quick tap away from the base does not click', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    final g = await h.touch(spot(h, 'stick-left'));
    await h.lift(g);
    await h.settle(300);
    expect(h.bt.reports.any((b) => XInputState.decode(b).has(XB.ls)), isFalse);
  });

  testWidgets('a drag is never mistaken for a click', (t) async {
    final h = await Harness.launch(t, prefs: {'floatingSticks': false}, size: landscape);
    await h.connect();
    final base = h.rectOf('stick-left').center;
    final g = await h.touch(base);
    await h.drag(g, base + const Offset(120, 0));
    await h.lift(g);
    await h.settle(300);
    expect(h.bt.reports.any((b) => XInputState.decode(b).has(XB.ls)), isFalse);
  });
}
