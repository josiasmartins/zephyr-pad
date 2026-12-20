import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum LinkState { unsupported, needsPermission, btOff, starting, ready, connecting, connected }

class HostDevice {
  HostDevice(this.name, this.address, this.major);
  final String name, address;
  final int major;
  bool get isComputer => major == 0x0100;
  bool get isPhone => major == 0x0200;
  bool get isHost => isComputer || isPhone || major == 0x0400; // PC, phone/tablet, TV
  int get rank => isComputer ? 0 : (isPhone ? 1 : (isHost ? 2 : 3));
}

class HidService extends ChangeNotifier {
  static const _method = MethodChannel('zephyr/hid');
  static const _events = EventChannel('zephyr/hid/events');
  static const _report = BasicMessageChannel<ByteData>('zephyr/hid/report', BinaryCodec());

  LinkState state = LinkState.starting;
  String? hostName, hostAddress;
  List<HostDevice> devices = [];
  bool haptics = true;
  bool floatingSticks = true;
  bool rumble = true;
  /// Touch-pressure range (0..1) learned by the calibration; null = not calibrated.
  double? pressureLo, pressureHi;
  bool get pressureReady => pressureLo != null && pressureHi != null && pressureHi! - pressureLo! > 0.04;
  bool xinput = true; // true: Xbox layout (Windows XInput). false: generic Android/Linux
  String? lastHost;
  StreamSubscription? _sub;
  SharedPreferences? _prefs;
  bool _triedAuto = false;
  String originalName = '';
  String? customName;

  /// Name other devices see. Default: Zephyr Pad - <phone name>.
  String get displayName => customName ?? 'Zephyr Pad - $originalName';

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
    haptics = _prefs!.getBool('haptics') ?? true;
    floatingSticks = _prefs!.getBool('floatingSticks') ?? true;
    rumble = _prefs!.getBool('rumble') ?? true;
    pressureLo = _prefs!.getDouble('pressureLo');
    pressureHi = _prefs!.getDouble('pressureHi');
    _method.invokeMethod('setRumble', {'enabled': rumble});
    xinput = _prefs!.getBool('xinput') ?? true;
    lastHost = _prefs!.getString('lastHost');
    customName = _prefs!.getString('customName');
    _sub ??= _events.receiveBroadcastStream().listen(_onEvent);
    await _refresh();
  }

  Future<void> _refresh() async {
    final s = Map<String, dynamic>.from(await _method.invokeMethod('status'));
    if (s['supported'] != true) return _set(LinkState.unsupported);
    if (s['permission'] != true) return _set(LinkState.needsPermission);
    if (s['enabled'] != true) return _set(LinkState.btOff);
    await _loadDevices();
    if (s['registered'] == true) {
      if (state != LinkState.connected && state != LinkState.connecting) _set(LinkState.ready);
    } else {
      _set(LinkState.starting);
      originalName = await _method.invokeMethod<String>('originalName') ?? 'Android';
      await _method.invokeMethod('setName', {'name': displayName});
      await _method.invokeMethod('start', {'name': displayName, 'xinput': xinput});
    }
  }

  Future<void> retry() => _refresh();

  Future<void> grantPermission() async {
    final ok = await _method.invokeMethod<bool>('requestPermission') ?? false;
    if (ok) await _refresh();
  }

  Future<void> _loadDevices() async {
    final raw = await _method.invokeMethod<List>('pairedDevices') ?? [];
    devices = raw
        .map((e) => Map<String, dynamic>.from(e as Map))
        .map((m) => HostDevice(m['name'] as String, m['address'] as String, m['major'] as int))
        .toList()
      ..sort((a, b) => a.rank.compareTo(b.rank));
    notifyListeners();
  }

  void _onEvent(dynamic e) {
    final m = Map<String, dynamic>.from(e as Map);
    switch (m['state']) {
      case 'ready':
        _set(LinkState.ready);
        _loadDevices();
        _autoConnect();
      case 'connecting':
        hostName = m['name'];
        hostAddress = m['address'];
        _set(LinkState.connecting);
      case 'connected':
        hostName = m['name'];
        hostAddress = m['address'];
        _prefs?.setString('lastHost', hostAddress!);
        lastHost = hostAddress;
        _set(LinkState.connected);
      case 'disconnected':
        _set(LinkState.ready);
      case 'unavailable':
        _set(LinkState.starting);
    }
  }

  void _autoConnect() {
    if (_triedAuto || lastHost == null) return;
    _triedAuto = true;
    if (devices.any((d) => d.address == lastHost)) connect(lastHost!);
  }

  Future<bool> connect(String address) async =>
      await _method.invokeMethod<bool>('connect', {'address': address}) ?? false;

  /// Pass null/empty to go back to the default name.
  Future<void> rename(String? name) async {
    final n = name?.trim();
    customName = (n == null || n.isEmpty) ? null : n;
    if (customName == null) {
      await _prefs?.remove('customName');
    } else {
      await _prefs?.setString('customName', customName!);
    }
    await _method.invokeMethod('setName', {'name': displayName});
    notifyListeners();
  }

  /// Gives the phone its original Bluetooth name back.
  Future<void> restoreOriginalName() =>
      _method.invokeMethod('setName', {'name': originalName});

  Future<void> disconnect() => _method.invokeMethod('disconnect');
  Future<void> makeDiscoverable() => _method.invokeMethod('discoverable');
  Future<void> openBluetoothSettings() => _method.invokeMethod('openBluetoothSettings');

  /// Switches the HID layout. The host caches it at pairing, so it must be re-paired.
  Future<void> setXInput(bool v) async {
    if (v == xinput) return;
    xinput = v;
    await _prefs?.setBool('xinput', v);
    _set(LinkState.starting);
    await _method.invokeMethod('stop');
    await Future<void>.delayed(const Duration(milliseconds: 400));
    await _refresh();
  }

  Future<void> setFloatingSticks(bool v) async {
    floatingSticks = v;
    await _prefs?.setBool('floatingSticks', v);
    notifyListeners();
  }

  Future<void> setRumble(bool v) async {
    rumble = v;
    await _prefs?.setBool('rumble', v);
    await _method.invokeMethod('setRumble', {'enabled': v});
    notifyListeners();
  }

  Future<void> setPressureRange(double? lo, double? hi) async {
    pressureLo = lo;
    pressureHi = hi;
    if (lo == null || hi == null) {
      await _prefs?.remove('pressureLo');
      await _prefs?.remove('pressureHi');
    } else {
      await _prefs?.setDouble('pressureLo', lo);
      await _prefs?.setDouble('pressureHi', hi);
    }
    notifyListeners();
  }

  Future<void> setHaptics(bool v) async {
    haptics = v;
    await _prefs?.setBool('haptics', v);
    notifyListeners();
  }

  /// Fire-and-forget: the native side coalesces, keeping only the newest report.
  void sendReport(Uint8List report) {
    _report.send(ByteData.sublistView(Uint8List.fromList(report)));
  }

  void _set(LinkState s) {
    state = s;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}


