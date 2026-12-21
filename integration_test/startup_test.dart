//! Starting the app: what it asks of Bluetooth, and what it shows when Bluetooth is not ready.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_hid_platform.dart';
import 'support/harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('starts advertising as "Zephyr Pad - <phone name>" in Windows Xbox mode', (t) async {
    final h = await Harness.launch(t);
    expect(h.bt.advertisedName, 'Zephyr Pad - POCO X8 Pro Max');
    expect(h.bt.bluetoothName, 'Zephyr Pad - POCO X8 Pro Max');
    expect(h.bt.xinputMode, isTrue);
    expect(h.bt.calls, containsAllInOrder(['status', 'setName:Zephyr Pad - POCO X8 Pro Max', 'start:xinput=true']));
    expect(h.bt.count('start'), 1, reason: 'it must not start twice');
  });

  testWidgets('shows how to pair while it waits for Windows', (t) async {
    final h = await Harness.launch(t);
    expect(h.key('ble-waiting'), findsOneWidget);
    expect(find.text('Aguardando o Windows…'), findsOneWidget);
    expect(find.textContaining('Adicionar dispositivo'), findsOneWidget);
    expect(h.key('name-chip'), findsOneWidget);
  });

  testWidgets('says "Conectando…" while a host is pairing', (t) async {
    final h = await Harness.launch(t);
    h.bt.stackUnavailable();
    await h.settle();
    expect(h.key('state-starting'), findsOneWidget);
  });

  testWidgets('a phone without Bluetooth HID gets a clear message and never starts', (t) async {
    final h = await Harness.launch(t, bt: FakeHidPlatform(supported: false));
    expect(h.key('state-unsupported'), findsOneWidget);
    expect(find.text('Dispositivo incompatível'), findsOneWidget);
    expect(h.bt.count('start'), 0);
    expect(h.bt.count('setName'), 0);
  });

  testWidgets('asks for the Bluetooth permission, then starts once it is granted', (t) async {
    final h = await Harness.launch(t, bt: FakeHidPlatform(permission: false));
    expect(h.key('state-permission'), findsOneWidget);
    expect(h.bt.count('start'), 0);

    await h.tap('message-action');
    expect(h.bt.count('requestPermission'), 1);
    expect(h.bt.registered, isTrue);
    expect(h.key('ble-waiting'), findsOneWidget);
  });

  testWidgets('with Bluetooth off it offers the settings and recovers when the user comes back', (t) async {
    final h = await Harness.launch(t, bt: FakeHidPlatform(enabled: false));
    expect(h.key('state-bt-off'), findsOneWidget);
    expect(h.bt.count('start'), 0);

    await h.tap('message-action');
    expect(h.bt.count('openBluetoothSettings'), 1);

    // the user turns Bluetooth on and returns to the app
    h.bt.enabled = true;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await h.settle();
    expect(h.bt.registered, isTrue);
    expect(h.key('ble-waiting'), findsOneWidget);
  });

  testWidgets('coming back to the app does not restart an already running link', (t) async {
    final h = await Harness.launch(t);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await h.settle();
    expect(h.bt.count('start'), 1);
  });

  testWidgets('the layout preview opens without a host, sends nothing and goes back', (t) async {
    final h = await Harness.launch(t);
    await h.tap('preview-button');
    await h.rotate();
    expect(h.key('status-pill'), findsOneWidget);
    expect(find.text('Prévia'), findsOneWidget);

    await h.openMenu();
    expect(find.text('Prévia do layout'), findsOneWidget);
    await h.tap('menu-disconnect'); // reads "Voltar" in the preview
    expect(h.key('name-chip'), findsOneWidget, reason: 'back on the connect screen');
    expect(h.bt.reports, isEmpty, reason: 'the preview must not talk to the host');
    expect(h.bt.count('disconnect'), 0);
  });
}
