import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr_pad/hid/hid_service.dart';
import 'package:zephyr_pad/ui/controller_screen.dart';
import 'package:zephyr_pad/ui/widgets/analog_trigger.dart';

Widget host(Widget child) => MaterialApp(
      home: Align(alignment: Alignment.topLeft, child: SizedBox(width: 200, height: 100, child: child)),
    );

void main() {
  testWidgets('position mode: top is a light pull, bottom is a full pull', (t) async {
    final vals = <double>[];
    await t.pumpWidget(host(AnalogTrigger(label: 'LT', onChanged: vals.add, haptics: false)));
    var g = await t.startGesture(const Offset(100, 2));
    expect(vals.last, closeTo(0.3, 0.05));
    await g.up();
    expect(vals.last, 0);
    g = await t.startGesture(const Offset(100, 98));
    expect(vals.last, closeTo(1.0, 0.05));
    await g.up();
  });

  testWidgets('pressure mode follows touch pressure and releases to zero', (t) async {
    final vals = <double>[];
    await t.pumpWidget(host(AnalogTrigger(
        label: 'RT', onChanged: vals.add, haptics: false, pressureLo: 0.1, pressureHi: 0.6)));
    const pos = Offset(100, 50);
    t.binding.handlePointerEvent(const PointerDownEvent(
        pointer: 7, position: pos, pressure: 0.1, pressureMin: 0, pressureMax: 1));
    expect(vals.last, lessThan(0.2)); // light touch = light pull
    t.binding.handlePointerEvent(const PointerMoveEvent(
        pointer: 7, position: pos, pressure: 0.6, pressureMin: 0, pressureMax: 1));
    expect(vals.last, closeTo(1.0, 0.02)); // firm touch = full pull
    t.binding.handlePointerEvent(const PointerMoveEvent(
        pointer: 7, position: pos, pressure: 0.35, pressureMin: 0, pressureMax: 1));
    expect(vals.last, inInclusiveRange(0.4, 0.75)); // in between
    t.binding.handlePointerEvent(const PointerUpEvent(pointer: 7, position: pos));
    expect(vals.last, 0);
  });

  testWidgets('menu with all options fits a landscape phone', (t) async {
    await t.binding.setSurfaceSize(const Size(845, 390));
    await t.pumpWidget(MaterialApp(home: ControllerScreen(service: HidService(), preview: true)));
    await t.tapAt(const Offset(422, 20)); // status pill opens the menu
    await t.pumpAndSettle();
    expect(find.text('Vibração dos jogos'), findsOneWidget);
    expect(find.text('Calibrar gatilhos'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
