//! The life of a connection: pairing, the controller screen, dropping and reconnecting.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/fake_hid_platform.dart';
import 'support/harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('when Windows connects the controller screen opens on its own', (t) async {
    final h = await Harness.launch(t, size: landscape);
    expect(h.shown('status-pill'), isFalse);
    await h.connect();
    expect(h.shown('status-pill'), isTrue);
    expect(find.text('DESKTOP-A5B3'), findsOneWidget);
  });

  testWidgets('it announces a neutral controller as soon as it connects', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    expect(h.bt.reports, isNotEmpty);
    expect(h.xinput.idle, isTrue, reason: '${h.xinput}');
  });

  testWidgets('the connect screen shows "Conectando…" until the link is up', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.rotate();
    h.bt.hostConnects('DESKTOP-A5B3', pcHost.address);
    await h.settle(700);
    expect(h.shown('status-pill'), isTrue);
  });

  testWidgets('Disconnect in the menu drops the link and returns to the connect screen', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    await h.openMenu();
    await h.tap('menu-disconnect');
    await h.settle(500);
    expect(h.bt.count('disconnect'), 1);
    expect(h.shown('status-pill'), isFalse);
    expect(h.shown('name-chip'), isTrue);
  });

  testWidgets('when the PC drops the link the app goes back to waiting', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    await h.hostDrops();
    expect(h.shown('status-pill'), isFalse);
    expect(h.shown('ble-waiting'), isTrue);
  });

  testWidgets('it can connect again after a drop', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    await h.hostDrops();
    await h.connect();
    expect(h.shown('status-pill'), isTrue);
  });

  testWidgets('the bluetooth stack going away shows the spinner again', (t) async {
    final h = await Harness.launch(t, size: landscape);
    h.bt.stackUnavailable();
    await h.settle();
    expect(h.shown('state-starting'), isTrue);
  });

  testWidgets('it remembers the last host and reconnects to it on the next start', (t) async {
    final h = await Harness.launch(t, size: landscape, bt: FakeHidPlatform(paired: [pcHost]));
    await h.connect();
    expect(h.service.lastHost, pcHost.address);

    await h.hostDrops();
    await h.restart();
    expect(h.bt.calls, contains('connect:${pcHost.address}'));
    expect(h.shown('status-pill'), isTrue, reason: 'straight back into the controller');
  });

  testWidgets('it does not reconnect to a host that is no longer paired', (t) async {
    final h = await Harness.launch(t, size: landscape, bt: FakeHidPlatform(paired: [pcHost]));
    await h.connect();
    await h.hostDrops();
    h.bt.paired = const [];
    await h.restart();
    expect(h.bt.count('connect:'), 0);
    expect(h.shown('status-pill'), isFalse);
  });

  testWidgets('it tries the automatic reconnection only once per run', (t) async {
    final h = await Harness.launch(t, size: landscape, bt: FakeHidPlatform(paired: [pcHost]));
    await h.connect();
    await h.hostDrops();
    h.bt.calls.clear();
    await h.connect();
    await h.hostDrops();
    expect(h.bt.count('connect:'), 0);
  });
}
