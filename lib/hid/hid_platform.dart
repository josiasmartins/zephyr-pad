import 'dart:async';

import 'package:flutter/services.dart';

/// The native side of Zephyr Pad (Bluetooth HID, vibration, device name).
///
/// [HidService] only talks to this interface. The real implementation goes through
/// platform channels; the end-to-end tests plug in a fake Bluetooth stack instead.
abstract interface class HidPlatform {
  /// `{supported, permission, enabled, registered}`
  Future<Map<String, dynamic>> status();
  Future<bool> requestPermission();
  Future<String> originalName();
  Future<void> setName(String name);

  /// Starts advertising. [xinput] picks BLE Xbox mode (true) or classic HID (false).
  Future<void> start({required String name, required bool xinput});
  Future<void> stop();

  /// Paired devices as `{name, address, major}`.
  Future<List<Map<String, dynamic>>> pairedDevices();
  Future<bool> connect(String address);
  Future<void> disconnect();
  Future<void> makeDiscoverable();
  Future<void> openBluetoothSettings();
  Future<void> setRumble(bool enabled);

  /// Fire-and-forget: the native side keeps only the newest report.
  void sendReport(Uint8List report);

  /// `{state, name?, address?}` with state ready | connecting | connected | disconnected | unavailable.
  Stream<Map<String, dynamic>> get events;
}

/// [HidPlatform] backed by the Android platform channels.
class ChannelHidPlatform implements HidPlatform {
  static const method = MethodChannel('zephyr/hid');
  static const eventChannel = EventChannel('zephyr/hid/events');
  static const reportChannel = BasicMessageChannel<ByteData>('zephyr/hid/report', BinaryCodec());

  @override
  Future<Map<String, dynamic>> status() async =>
      Map<String, dynamic>.from(await method.invokeMethod('status') as Map);

  @override
  Future<bool> requestPermission() async => await method.invokeMethod<bool>('requestPermission') ?? false;

  @override
  Future<String> originalName() async => await method.invokeMethod<String>('originalName') ?? 'Android';

  @override
  Future<void> setName(String name) => method.invokeMethod('setName', {'name': name});

  @override
  Future<void> start({required String name, required bool xinput}) =>
      method.invokeMethod('start', {'name': name, 'xinput': xinput});

  @override
  Future<void> stop() => method.invokeMethod('stop');

  @override
  Future<List<Map<String, dynamic>>> pairedDevices() async {
    final raw = await method.invokeMethod<List>('pairedDevices') ?? const [];
    return [for (final e in raw) Map<String, dynamic>.from(e as Map)];
  }

  @override
  Future<bool> connect(String address) async =>
      await method.invokeMethod<bool>('connect', {'address': address}) ?? false;

  @override
  Future<void> disconnect() => method.invokeMethod('disconnect');

  @override
  Future<void> makeDiscoverable() => method.invokeMethod('discoverable');

  @override
  Future<void> openBluetoothSettings() => method.invokeMethod('openBluetoothSettings');

  @override
  Future<void> setRumble(bool enabled) => method.invokeMethod('setRumble', {'enabled': enabled});

  @override
  void sendReport(Uint8List report) {
    reportChannel.send(ByteData.sublistView(Uint8List.fromList(report)));
  }

  @override
  Stream<Map<String, dynamic>> get events =>
      eventChannel.receiveBroadcastStream().map((e) => Map<String, dynamic>.from(e as Map));
}
