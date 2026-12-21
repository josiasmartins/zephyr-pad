import 'dart:async';
import 'dart:typed_data';

import 'package:zephyr_pad/hid/hid_platform.dart';

/// A host (PC, phone, TV) the fake Bluetooth stack has paired with.
class FakeHost {
  const FakeHost(this.name, this.address, {this.major = 0x0100});
  final String name, address;

  /// Bluetooth major device class: 0x0100 computer, 0x0200 phone, 0x0400 audio/video.
  final int major;
}

/// Stands in for the Android Bluetooth stack, like Aurora's `fakeemu` stands in for an emulator.
///
/// It records everything the app asks of the native side ([calls], [reports]) and lets a test
/// play the other side: [hostConnects], [hostDisconnects], a missing permission, Bluetooth off...
class FakeHidPlatform implements HidPlatform {
  FakeHidPlatform({
    this.supported = true,
    this.permission = true,
    this.enabled = true,
    this.phoneName = 'POCO X8 Pro Max',
    this.paired = const [],
  }) : bluetoothName = phoneName;

  bool supported, permission, enabled;
  final String phoneName;
  List<FakeHost> paired;

  /// What the phone is currently called over Bluetooth.
  String bluetoothName;
  bool registered = false;

  /// Mode the app asked for on the last [start]: true = BLE Xbox, false = classic generic.
  bool? xinputMode;
  String? advertisedName;
  bool rumbleEnabled = true;

  /// When set, [connect] brings the link up after this delay instead of at once.
  Duration? connectDelay;

  /// Ordered log of native calls, like `AURORA_LOG`: `start:xinput=true`, `setName:...`.
  final calls = <String>[];

  /// Every report the app sent, oldest first.
  final reports = <Uint8List>[];

  final _events = StreamController<Map<String, dynamic>>.broadcast();

  int count(String prefix) => calls.where((c) => c.startsWith(prefix)).length;
  Uint8List get lastReport => reports.last;

  // ---- the other side of the link ----

  /// The host asks to connect and the link comes up.
  void hostConnects(String name, String address) {
    _events.add({'state': 'connecting', 'name': name, 'address': address});
    _events.add({'state': 'connected', 'name': name, 'address': address});
  }

  void hostDisconnects() => _events.add({'state': 'disconnected'});
  void stackUnavailable() => _events.add({'state': 'unavailable'});

  // ---- HidPlatform ----

  @override
  Future<Map<String, dynamic>> status() async {
    calls.add('status');
    return {'supported': supported, 'permission': permission, 'enabled': enabled, 'registered': registered};
  }

  @override
  Future<bool> requestPermission() async {
    calls.add('requestPermission');
    permission = true;
    return true;
  }

  @override
  Future<String> originalName() async => phoneName;

  @override
  Future<void> setName(String name) async {
    calls.add('setName:$name');
    bluetoothName = name;
  }

  @override
  Future<void> start({required String name, required bool xinput}) async {
    calls.add('start:xinput=$xinput');
    registered = true;
    xinputMode = xinput;
    advertisedName = name;
    scheduleMicrotask(() => _events.add({'state': 'ready'}));
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
    registered = false;
  }

  @override
  Future<List<Map<String, dynamic>>> pairedDevices() async => [
        for (final h in paired) {'name': h.name, 'address': h.address, 'major': h.major},
      ];

  @override
  Future<bool> connect(String address) async {
    calls.add('connect:$address');
    final host = paired.where((h) => h.address == address).firstOrNull;
    if (host == null) return false;
    if (connectDelay == null) {
      hostConnects(host.name, host.address);
    } else {
      Timer(connectDelay!, () => hostConnects(host.name, host.address));
    }
    return true;
  }

  @override
  Future<void> disconnect() async {
    calls.add('disconnect');
    hostDisconnects();
  }

  @override
  Future<void> makeDiscoverable() async => calls.add('discoverable');

  @override
  Future<void> openBluetoothSettings() async => calls.add('openBluetoothSettings');

  @override
  Future<void> setRumble(bool enabled) async {
    calls.add('setRumble:$enabled');
    rumbleEnabled = enabled;
  }

  @override
  void sendReport(Uint8List report) => reports.add(Uint8List.fromList(report));

  @override
  Stream<Map<String, dynamic>> get events => _events.stream;
}
