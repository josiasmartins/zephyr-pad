//! The Dart <-> Kotlin contract: channel names and arguments the Android code listens for.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:zephyr_pad/hid/hid_platform.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final calls = <MethodCall>[];
  final reports = <ByteData>[];

  setUp(() {
    calls.clear();
    reports.clear();
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(ChannelHidPlatform.method, (call) async {
      calls.add(call);
      return switch (call.method) {
        'status' => {'supported': true, 'permission': true, 'enabled': true, 'registered': false},
        'originalName' => 'Moto',
        'pairedDevices' => [
            {'name': 'PC', 'address': 'AA', 'major': 0x0100},
          ],
        'connect' || 'requestPermission' => true,
        _ => null,
      };
    });
    m.setMockMessageHandler('zephyr/hid/report', (message) async {
      reports.add(ByteData.sublistView(message!));
      return null;
    });
  });

  tearDown(() {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(ChannelHidPlatform.method, null);
    m.setMockMessageHandler('zephyr/hid/report', null);
  });

  final platform = ChannelHidPlatform();

  test('uses the channel names the Kotlin side registers', () {
    expect(ChannelHidPlatform.method.name, 'zephyr/hid');
    expect(ChannelHidPlatform.eventChannel.name, 'zephyr/hid/events');
    expect(ChannelHidPlatform.reportChannel.name, 'zephyr/hid/report');
  });

  test('status() and the simple calls', () async {
    expect((await platform.status())['supported'], isTrue);
    expect(await platform.originalName(), 'Moto');
    expect(await platform.requestPermission(), isTrue);
    expect(await platform.pairedDevices(), [
      {'name': 'PC', 'address': 'AA', 'major': 0x0100},
    ]);
    expect(await platform.connect('AA'), isTrue);
    await platform.disconnect();
    await platform.stop();
    await platform.makeDiscoverable();
    await platform.openBluetoothSettings();
    expect(calls.map((c) => c.method), [
      'status', 'originalName', 'requestPermission', 'pairedDevices', 'connect',
      'disconnect', 'stop', 'discoverable', 'openBluetoothSettings',
    ]);
    expect(calls[4].arguments, {'address': 'AA'});
  });

  test('start, setName and setRumble carry the arguments Kotlin reads', () async {
    await platform.start(name: 'Zephyr Pad - Moto', xinput: true);
    await platform.setName('X');
    await platform.setRumble(false);
    expect(calls[0].method, 'start');
    expect(calls[0].arguments, {'name': 'Zephyr Pad - Moto', 'xinput': true});
    expect(calls[1].arguments, {'name': 'X'});
    expect(calls[2].method, 'setRumble');
    expect(calls[2].arguments, {'enabled': false});
  });

  test('a report goes out as raw bytes on its own channel', () async {
    platform.sendReport(Uint8List.fromList([1, 2, 3, 250]));
    await Future<void>.delayed(Duration.zero);
    expect(reports, hasLength(1));
    expect(reports.single.buffer.asUint8List(reports.single.offsetInBytes, reports.single.lengthInBytes), [1, 2, 3, 250]);
  });
}
