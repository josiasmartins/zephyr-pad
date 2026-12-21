//! The Bluetooth name other devices see.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> rename(Harness h, String name) async {
    await h.tap('name-chip');
    await h.tester.enterText(h.key('name-field'), name);
    await h.tap('name-save');
  }

  testWidgets('shows the default name on the chip', (t) async {
    await Harness.launch(t);
    expect(find.text('Zephyr Pad - POCO X8 Pro Max'), findsOneWidget);
  });

  testWidgets('a custom name is applied to Bluetooth right away', (t) async {
    final h = await Harness.launch(t);
    await rename(h, 'Meu controle');
    expect(h.bt.bluetoothName, 'Meu controle');
    expect(find.text('Meu controle'), findsOneWidget);
  });

  testWidgets('the custom name is advertised after a restart', (t) async {
    final h = await Harness.launch(t);
    await rename(h, 'Meu controle');
    await h.restart();
    expect(h.bt.advertisedName, 'Meu controle');
    expect(find.text('Meu controle'), findsOneWidget);
  });

  testWidgets('an empty or blank name goes back to the default', (t) async {
    final h = await Harness.launch(t, prefs: {'customName': 'Antigo'});
    expect(find.text('Antigo'), findsOneWidget);
    await rename(h, '   ');
    expect(h.bt.bluetoothName, 'Zephyr Pad - POCO X8 Pro Max');
    expect(find.text('Zephyr Pad - POCO X8 Pro Max'), findsOneWidget);
  });

  testWidgets('"Padrão" drops the custom name', (t) async {
    final h = await Harness.launch(t, prefs: {'customName': 'Antigo'});
    await h.tap('name-chip');
    await h.tap('name-default');
    expect(h.bt.bluetoothName, 'Zephyr Pad - POCO X8 Pro Max');
    await h.restart();
    expect(h.bt.advertisedName, 'Zephyr Pad - POCO X8 Pro Max');
  });

  testWidgets('"Nome original do celular" gives the phone its own name back', (t) async {
    final h = await Harness.launch(t, prefs: {'customName': 'Antigo'});
    await h.tap('name-chip');
    await h.tap('name-original');
    expect(h.bt.bluetoothName, 'POCO X8 Pro Max');
    expect(find.text('POCO X8 Pro Max'), findsOneWidget);
    await h.restart();
    expect(h.bt.advertisedName, 'POCO X8 Pro Max', reason: 'it keeps using the phone name');
  });

  testWidgets('the name dialog limits the name to 40 characters', (t) async {
    final h = await Harness.launch(t);
    await h.tap('name-chip');
    await t.enterText(h.key('name-field'), 'x' * 60);
    await h.tap('name-save');
    expect(h.bt.bluetoothName.length, 40);
  });
}
