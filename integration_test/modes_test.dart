//! The two Bluetooth modes: Windows Xbox (BLE) and Android / others (classic HID).
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_hid_platform.dart';
import 'support/harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const tv = FakeHost('Sala TV', 'AA:BB:CC:00:00:03', major: 0x0400);
  const phone = FakeHost('Pixel da Ana', 'AA:BB:CC:00:00:02', major: 0x0200);
  const headset = FakeHost('Fone', 'AA:BB:CC:00:00:04', major: 0x0400 + 1);

  Future<void> pickMode(Harness h, String label) async {
    await h.tester.tap(find.descendant(of: h.key('mode-switch'), matching: find.text(label)));
    await h.settle(1000); // the app waits 400 ms between stopping and restarting
  }

  testWidgets('Windows · Xbox is the default and is selected on the switch', (t) async {
    final h = await Harness.launch(t);
    final sel = t.widget<SegmentedButton<bool>>(h.key('mode-switch')).selected;
    expect(sel, {true});
    expect(find.textContaining('controle Xbox (XInput)'), findsOneWidget);
    expect(h.key('make-discoverable'), findsNothing, reason: 'BLE mode has no discoverable button');
  });

  testWidgets('switching to Android / outros restarts the link as a classic generic gamepad', (t) async {
    final h = await Harness.launch(t, bt: FakeHidPlatform(paired: [pcHost]));
    await pickMode(h, 'Android / outros');
    expect(h.bt.calls, containsAllInOrder(['start:xinput=true', 'stop', 'start:xinput=false']));
    expect(h.bt.xinputMode, isFalse);
    expect(h.key('make-discoverable'), findsOneWidget);
    expect(find.textContaining('Gamepad genérico'), findsOneWidget);
  });

  testWidgets('the chosen mode is remembered after a restart', (t) async {
    final h = await Harness.launch(t);
    await pickMode(h, 'Android / outros');
    await h.restart();
    expect(h.bt.xinputMode, isFalse);
    await pickMode(h, 'Windows · Xbox');
    await h.restart();
    expect(h.bt.xinputMode, isTrue);
  });

  testWidgets('tapping the mode that is already selected does nothing', (t) async {
    final h = await Harness.launch(t);
    await pickMode(h, 'Windows · Xbox');
    expect(h.bt.count('stop'), 0);
    expect(h.bt.count('start'), 1);
  });

  testWidgets('classic mode lists paired devices, computers first', (t) async {
    final h = await Harness.launch(t, prefs: {'xinput': false}, bt: FakeHidPlatform(paired: [headset, tv, phone, pcHost]));
    final order = [for (final d in h.service.devices) d.name];
    expect(order, ['DESKTOP-A5B3', 'Pixel da Ana', 'Sala TV', 'Fone']);
    for (final host in [pcHost, phone, tv, headset]) {
      expect(h.key('device-${host.address}'), findsOneWidget);
    }
  });

  testWidgets('classic mode with nothing paired says so', (t) async {
    await Harness.launch(t, prefs: {'xinput': false});
    expect(find.text('Nenhum dispositivo pareado ainda.'), findsOneWidget);
  });

  testWidgets('classic mode: tapping a device connects to it and opens the controller', (t) async {
    final h = await Harness.launch(t, prefs: {'xinput': false}, bt: FakeHidPlatform(paired: [pcHost, tv]));
    await h.tapDevice(tv);
    expect(h.bt.calls, contains('connect:${tv.address}'));
    expect(h.key('status-pill'), findsOneWidget);
    expect(find.text('Sala TV'), findsOneWidget, reason: 'the pill shows the host');
  });

  testWidgets('classic mode: "Tornar visível" and the Bluetooth settings button reach the system', (t) async {
    final h = await Harness.launch(t, prefs: {'xinput': false});
    await h.tap('make-discoverable');
    await h.tap('bt-settings');
    expect(h.bt.count('discoverable'), 1);
    expect(h.bt.count('openBluetoothSettings'), 1);
  });
}
