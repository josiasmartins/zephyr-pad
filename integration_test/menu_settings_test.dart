import 'dart:ui' show Size;

//! The in-game menu: each switch changes behaviour and is remembered.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('every option starts on', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    await h.openMenu();
    for (final k in ['menu-haptics', 'menu-rumble', 'menu-floating']) {
      expect(h.switchValue(k), isTrue, reason: k);
    }
  });

  testWidgets('the menu names the connected PC', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    await h.openMenu();
    expect(find.text('DESKTOP-A5B3'), findsWidgets);
  });

  testWidgets('game vibration: the native side is told on start, on change and after a restart', (t) async {
    final h = await Harness.launch(t, size: landscape);
    expect(h.bt.calls, contains('setRumble:true'), reason: 'told at start');
    await h.connect();
    await h.openMenu();
    await h.toggle('menu-rumble');
    expect(h.bt.rumbleEnabled, isFalse);
    expect(h.switchValue('menu-rumble'), isFalse);
    expect((await SharedPreferences.getInstance()).getBool('rumble'), isFalse);

    await h.restart();
    expect(h.bt.rumbleEnabled, isFalse, reason: 'the saved choice is pushed to the native side again');
    await h.connect();
    await h.openMenu();
    expect(h.switchValue('menu-rumble'), isFalse);
    await h.toggle('menu-rumble');
    expect(h.bt.rumbleEnabled, isTrue);
  });

  testWidgets('touch haptics are remembered', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    await h.openMenu();
    await h.toggle('menu-haptics');
    expect((await SharedPreferences.getInstance()).getBool('haptics'), isFalse);
    await h.restart();
    await h.connect();
    await h.openMenu();
    expect(h.switchValue('menu-haptics'), isFalse);
  });

  testWidgets('floating sticks: off makes the touch area smaller, and it is remembered', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    final wide = h.rectOf('stick-left').width;
    await h.openMenu();
    await h.toggle('menu-floating');
    await h.closeMenu();
    expect(h.rectOf('stick-left').width, lessThan(wide));
    expect((await SharedPreferences.getInstance()).getBool('floatingSticks'), isFalse);

    await h.restart();
    await h.connect();
    expect(h.rectOf('stick-left').width, lessThan(wide));
  });

  testWidgets('the menu fits a small landscape phone without overflowing', (t) async {
    final h = await Harness.launch(t, size: const Size(640, 360));
    await h.connect();
    await h.openMenu();
    expect(t.takeException(), isNull);
    expect(h.key('menu-disconnect'), findsOneWidget);
  });

  testWidgets('the controller fits small and large landscape phones without overflowing', (t) async {
    for (final size in [const Size(640, 360), const Size(760, 360), const Size(845, 390), const Size(960, 440)]) {
      final h = await Harness.launch(t, size: size);
      await h.connect();
      expect(t.takeException(), isNull, reason: '$size');
      for (final k in ['btn-lb', 'btn-rb', 'btn-l3', 'btn-r3', 'btn-back', 'btn-guide', 'btn-start', 'trigger-lt', 'trigger-rt', 'dpad', 'face-buttons', 'stick-left', 'stick-right']) {
        final r = h.rectOf(k);
        expect(r.left, greaterThanOrEqualTo(-0.5), reason: '$k at $size');
        expect(r.right, lessThanOrEqualTo(size.width + 0.5), reason: '$k at $size');
        expect(r.bottom, lessThanOrEqualTo(size.height + 0.5), reason: '$k at $size');
      }
    }
  });
}
