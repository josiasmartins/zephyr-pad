//! Learning the touch pressure range of this phone.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<Harness> openCalibration(WidgetTester t, {Map<String, Object> prefs = const {}}) async {
    final h = await Harness.launch(t, prefs: prefs, size: landscape);
    await h.connect();
    await h.openMenu();
    await h.tap('menu-calibrate');
    expect(h.key('cal-area'), findsOneWidget);
    return h;
  }

  bool saveEnabled(Harness h) => h.tester.widget<FilledButton>(h.key('cal-save')).onPressed != null;

  testWidgets('the menu says triggers follow the touch position until they are calibrated', (t) async {
    final h = await Harness.launch(t, size: landscape);
    await h.connect();
    await h.openMenu();
    expect(find.textContaining('posição do toque'), findsOneWidget);
  });

  testWidgets('a light and a firm press teach the range and it is saved', (t) async {
    final h = await openCalibration(t);
    expect(saveEnabled(h), isFalse, reason: 'nothing measured yet');

    await h.samplePressure(0.12);
    expect(saveEnabled(h), isFalse, reason: 'one value is not a range');
    await h.samplePressure(0.7);
    await h.settle(100);
    expect(find.textContaining('leve 12%'), findsOneWidget);
    expect(find.textContaining('forte 70%'), findsOneWidget);
    expect(saveEnabled(h), isTrue);

    await h.tap('cal-save');
    expect(h.service.pressureReady, isTrue);
    expect(h.service.pressureLo, closeTo(0.12, 1e-9));
    expect(h.service.pressureHi, closeTo(0.7, 1e-9));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble('pressureLo'), closeTo(0.12, 1e-9));
    expect(prefs.getDouble('pressureHi'), closeTo(0.7, 1e-9));
  });

  testWidgets('a range that is too small cannot be saved', (t) async {
    final h = await openCalibration(t);
    await h.samplePressure(0.40);
    await h.samplePressure(0.42);
    await h.settle(100);
    expect(saveEnabled(h), isFalse);
    expect(find.textContaining('pequena demais'), findsOneWidget);
  });

  testWidgets('a screen with no pressure sensor says so and offers position mode', (t) async {
    final h = await openCalibration(t);
    await h.samplePressure(0.0, sensor: false);
    await h.settle(100);
    expect(find.text('Este aparelho não informa pressão'), findsOneWidget);
    expect(saveEnabled(h), isFalse);
    expect(find.textContaining('posição do toque (em cima'), findsOneWidget);
  });

  testWidgets('"Usar posição do toque" forgets a saved calibration', (t) async {
    final h = await openCalibration(t, prefs: {'pressureLo': 0.1, 'pressureHi': 0.6});
    expect(h.service.pressureReady, isTrue);
    await h.tap('cal-position');
    expect(h.service.pressureReady, isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('pressureLo'), isFalse);
    expect(prefs.containsKey('pressureHi'), isFalse);
  });

  testWidgets('the saved calibration is used by the triggers after a restart', (t) async {
    final h = await openCalibration(t);
    await h.samplePressure(0.1);
    await h.samplePressure(0.6);
    await h.tap('cal-save');

    await h.restart();
    await h.connect();
    expect(h.service.pressureLo, closeTo(0.1, 1e-9));
    final trigger = h.centerOf('trigger-lt');
    final p = h.pointerDown(trigger, 0.6);
    expect(h.xinput.lt, 255);
    h.pointerUp(p, trigger);
  });

  testWidgets('the menu reflects a calibrated phone', (t) async {
    final h = await Harness.launch(t, prefs: {'pressureLo': 0.1, 'pressureHi': 0.6}, size: landscape);
    await h.connect();
    await h.openMenu();
    expect(find.text('Seguem a pressão do toque'), findsOneWidget);
  });
}
