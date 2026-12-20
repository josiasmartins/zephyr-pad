import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr_pad/ui/widgets/analog_stick.dart';

void main() {
  Future<(List<Offset>, List<int>)> pump(WidgetTester t, {bool floating = true}) async {
    final values = <Offset>[];
    final clicks = <int>[];
    await t.pumpWidget(MaterialApp(
      home: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 400,
          height: 300,
          child: AnalogStick(
            baseSize: 150,
            homeDx: 75,
            floating: floating,
            onChanged: (x, y) => values.add(Offset(x, y)),
            onClick: () => clicks.add(1),
          ),
        ),
      ),
    ));
    return (values, clicks);
  }

  testWidgets('floating: base starts where the finger lands, not at home', (t) async {
    final (values, _) = await pump(t);
    final g = await t.startGesture(const Offset(300, 100)); // far from home (75, 225)
    expect(values.last, Offset.zero); // landing point is the neutral position
    await g.moveBy(const Offset(46.5, 0)); // full travel = 0.31 * baseSize
    expect(values.last.dx, closeTo(1.0, 0.01));
    expect(values.last.dy, closeTo(0.0, 0.01));
    await g.moveBy(const Offset(100, 0)); // beyond travel stays clamped to the unit circle
    expect(values.last.distance, closeTo(1.0, 0.001));
    await g.up();
    expect(values.last, Offset.zero);
  });

  testWidgets('fixed mode: neutral point is the home position', (t) async {
    final (values, _) = await pump(t, floating: false);
    final g = await t.startGesture(const Offset(75 + 46.5, 225)); // right of home
    expect(values.last.dx, closeTo(1.0, 0.01));
    await g.up();
  });

  testWidgets('L3 click only from a quick tap on the home base', (t) async {
    final (_, clicks) = await pump(t);
    var g = await t.startGesture(const Offset(300, 100)); // elsewhere in the region
    await g.up();
    expect(clicks, isEmpty);
    g = await t.startGesture(const Offset(75, 225)); // on the home base
    await g.up();
    expect(clicks.length, 1);
  });

  testWidgets('base is kept inside the touch region near the edges', (t) async {
    final (values, _) = await pump(t);
    final g = await t.startGesture(const Offset(399, 299)); // corner
    await g.moveBy(const Offset(-46.5, 0)); // moves left from the clamped centre
    // The centre is clamped to (325, 225) so the base stays inside the region. The finger
    // (352.5, 299) is then (27.5, 74) away; scaled by travel 46.5 and normalised to the unit circle.
    const vx = 27.5 / 46.5, vy = 74 / 46.5;
    final len = Offset(vx, vy).distance;
    expect(values.last.dx, closeTo(vx / len, 0.01));
    expect(values.last.dy, closeTo(vy / len, 0.01));
    await g.up();
  });
}
