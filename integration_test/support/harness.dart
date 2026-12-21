
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr_pad/app.dart';
import 'package:zephyr_pad/hid/hid_service.dart';

import 'fake_hid_platform.dart';
import 'windows_view.dart';

/// Phone held upright (connect screen) and on its side (controller screen).
const portrait = Size(412, 915);
const landscape = Size(845, 390);

const pcHost = FakeHost('DESKTOP-A5B3', 'AA:BB:CC:00:00:01');

/// Opens the real app against a [FakeHidPlatform] with isolated preferences and drives it like a user.
class Harness {
  Harness._(this.tester, this.bt, this.size);

  final WidgetTester tester;
  final FakeHidPlatform bt;
  final Size size;
  late HidService service;

  /// How many haptic ticks the app asked the phone for.
  int haptics = 0;
  int _nextPointer = 100;

  /// [prefs] starts the app with those saved settings; null keeps what an earlier [launch] or
  /// [restart] in the same test saved.
  static Future<Harness> launch(
    WidgetTester tester, {
    FakeHidPlatform? bt,
    Map<String, Object>? prefs = const {},
    Size size = landscape,
  }) async {
    if (prefs != null) SharedPreferences.setMockInitialValues(prefs);
    final h = Harness._(tester, bt ?? FakeHidPlatform(), size);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') h.haptics++;
      return null;
    });
    await tester.binding.setSurfaceSize(portrait); // the app starts upright and turns when the pad opens
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });
    await h._boot();
    return h;
  }

  Future<void> _boot() async {
    service = HidService(platform: bt);
    await tester.pumpWidget(ZephyrApp(service: service));
    await settle();
  }

  /// Kills the app and opens it again, as if the user swiped it away. Saved settings stay.
  Future<void> restart() async {
    await tester.pumpWidget(const SizedBox());
    await settle();
    service.dispose(); // a dead app must stop listening to Bluetooth
    bt
      ..registered = false
      ..calls.clear()
      ..reports.clear();
    await _boot();
  }

  /// Lets timers, futures and route transitions run. `pumpAndSettle` cannot be used because
  /// the connect screen has a spinner that never stops.
  Future<void> settle([int ms = 600]) async {
    for (var t = 0; t < ms; t += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  // ---- link ----

  /// Turns the phone on its side, as the controller screen asks for.
  Future<void> rotate() async {
    await tester.binding.setSurfaceSize(size);
    await tester.pump();
  }

  /// A PC pairs with the phone and the controller screen opens.
  Future<void> connect([FakeHost host = pcHost]) async {
    await rotate();
    bt.hostConnects(host.name, host.address);
    await settle(700);
  }

  /// Taps a paired device in the classic-mode list; the link comes up a moment later.
  Future<void> tapDevice(FakeHost host) async {
    bt.connectDelay = const Duration(milliseconds: 200);
    await tester.tap(key('device-${host.address}'));
    await rotate();
    await settle(900);
  }

  Future<void> hostDrops() async {
    bt.hostDisconnects();
    await settle(700);
  }

  // ---- finding things ----

  Finder key(String k) => find.byKey(ValueKey(k));
  bool shown(String k) => key(k).evaluate().isNotEmpty;

  /// Keeps the tap away from other widgets stacked on top.
  Future<void> tap(String k) async {
    await tester.tap(key(k));
    await settle(350);
  }

  Future<void> openMenu() async {
    await tap('status-pill');
    expect(key('menu-haptics'), findsOneWidget, reason: 'the menu did not open');
  }

  Future<void> closeMenu() async {
    await tester.tapAt(const Offset(10, 10));
    await settle(400);
  }

  Future<void> toggle(String k) async {
    await tester.tap(key(k));
    await settle(200);
  }

  bool switchValue(String k) => tester.widget<SwitchListTile>(key(k)).value;

  // ---- touching the controller ----

  Offset centerOf(String k) => tester.getCenter(key(k));
  Rect rectOf(String k) => tester.getRect(key(k));

  Future<TestGesture> touch(Offset at) async {
    final g = await tester.startGesture(at);
    await tester.pump(const Duration(milliseconds: 16));
    return g;
  }

  Future<void> lift(TestGesture g) async {
    await g.up();
    await tester.pump(const Duration(milliseconds: 16));
  }

  /// Presses a widget, runs [check] while it is held, then releases it.
  Future<void> hold(String k, void Function() check) async {
    final g = await touch(centerOf(k));
    check();
    await lift(g);
  }

  Future<void> drag(TestGesture g, Offset to) async {
    await g.moveTo(to);
    await tester.pump(const Duration(milliseconds: 16));
  }

  /// Raw events must be marked as coming from the test, or the integration binding drops them.
  void _send(PointerEvent e) => tester.binding.handlePointerEventForSource(e, source: TestBindingEventSource.test);

  /// A finger that reports touch pressure (the test gesture API cannot).
  ///
  /// [sensor] false mimics a screen that reports no pressure range at all.
  int pointerDown(Offset at, double pressure, {bool sensor = true}) {
    final id = _nextPointer++;
    _send(PointerDownEvent(
        viewId: tester.view.viewId, pointer: id, position: at, pressure: pressure, pressureMin: 0, pressureMax: sensor ? 1 : 0));
    return id;
  }

  void pointerMove(int id, Offset at, double pressure, {bool sensor = true}) =>
      _send(PointerMoveEvent(
          pointer: id, position: at, pressure: pressure, pressureMin: 0, pressureMax: sensor ? 1 : 0));

  void pointerUp(int id, Offset at) => _send(PointerUpEvent(viewId: tester.view.viewId, pointer: id, position: at));

  /// Feeds one pressure sample to the calibration area. The listener is called directly
  /// because the dialog route does not receive synthetic raw pointer events in tests.
  Future<void> samplePressure(double pressure, {bool sensor = true}) async {
    final area = tester.widget<Listener>(key('cal-area'));
    final event = PointerMoveEvent(
        viewId: tester.view.viewId, pointer: 1, position: centerOf('cal-area'),
        pressure: pressure, pressureMin: 0, pressureMax: sensor ? 1 : 0);
    area.onPointerMove?.call(event);
    await tester.pump();
  }

  // ---- what the host sees ----

  XInputState get xinput => XInputState.decode(bt.lastReport);
  GenericState get generic => GenericState(bt.lastReport);
}
