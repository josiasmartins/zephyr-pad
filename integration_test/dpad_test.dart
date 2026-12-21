//! The 8-way D-pad.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/fake_hid_platform.dart';
import 'support/harness.dart';
import 'support/windows_view.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const up = Offset(0, -1), down = Offset(0, 1), left = Offset(-1, 0), right = Offset(1, 0);
  final directions = {
    'up': (up, XB.dpadUp),
    'down': (down, XB.dpadDown),
    'left': (left, XB.dpadLeft),
    'right': (right, XB.dpadRight),
    'up-right': (up + right, XB.dpadUp | XB.dpadRight),
    'up-left': (up + left, XB.dpadUp | XB.dpadLeft),
    'down-right': (down + right, XB.dpadDown | XB.dpadRight),
    'down-left': (down + left, XB.dpadDown | XB.dpadLeft),
  };

  directions.forEach((name, spec) {
    testWidgets('$name reads as the XInput D-pad direction', (t) async {
      final h = await Harness.launch(t, size: landscape);
      await h.connect();
      final r = h.rectOf('dpad');
      final g = await h.touch(r.center + spec.$1 * (r.width * 0.3));
      expect(h.xinput.buttons, spec.$2, reason: '${h.xinput}');
      await h.lift(g);
      expect(h.xinput.buttons, 0);
    });
  });

  testWidgets('the centre of the D-pad is a dead zone', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    final before = h.bt.reports.length;
    final g = await h.touch(h.centerOf('dpad'));
    expect(h.xinput.buttons, 0);
    await h.lift(g);
    expect(h.bt.reports.length, before, reason: 'nothing changed, nothing sent');
  });

  testWidgets('sliding the thumb round the D-pad changes direction without lifting', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    final r = h.rectOf('dpad');
    final g = await h.touch(r.center + up * (r.width * 0.3));
    expect(h.xinput.buttons, XB.dpadUp);
    await h.drag(g, r.center + right * (r.width * 0.3));
    expect(h.xinput.buttons, XB.dpadRight);
    await h.drag(g, r.center + down * (r.width * 0.3));
    expect(h.xinput.buttons, XB.dpadDown);
    await h.lift(g);
    expect(h.xinput.buttons, 0);
  });

  testWidgets('the D-pad and a face button work at the same time', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    final d = h.rectOf('dpad');
    final f = h.rectOf('face-buttons');
    final a = await h.touch(d.center + right * (d.width * 0.3));
    final b = await h.touch(f.center + down * (f.width * 0.3));
    expect(h.xinput.buttons, XB.dpadRight | XB.a);
    await h.lift(a);
    await h.lift(b);
  });

  testWidgets('classic mode reports the D-pad as a hat switch', (t) async {
    final h = await Harness.launch(t, prefs: {'xinput': false}, size: landscape, bt: FakeHidPlatform(paired: [pcHost]));
    await h.tapDevice(pcHost);
    final r = h.rectOf('dpad');
    final hats = {up: 1, up + right: 2, right: 3, down + right: 4, down: 5, down + left: 6, left: 7, up + left: 8};
    for (final e in hats.entries) {
      final g = await h.touch(r.center + e.key * (r.width * 0.3));
      expect(h.generic.hat, e.value, reason: 'direction ${e.key}');
      await h.lift(g);
      expect(h.generic.hat, 0);
    }
  });
}
