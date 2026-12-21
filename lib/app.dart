import 'package:material_ui/material_ui.dart';

import 'hid/hid_service.dart';
import 'theme.dart';
import 'ui/connect_screen.dart';

/// Root widget. The [service] can be injected (the end-to-end tests pass a fake Bluetooth stack).
class ZephyrApp extends StatefulWidget {
  const ZephyrApp({super.key, this.service});
  final HidService? service;

  @override
  State<ZephyrApp> createState() => _ZephyrAppState();
}

class _ZephyrAppState extends State<ZephyrApp> {
  late final HidService service = widget.service ?? HidService();

  @override
  void initState() {
    super.initState();
    service.init();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Zephyr Pad',
      debugShowCheckedModeBanner: false,
      theme: Z.theme(),
      home: ConnectScreen(service: service),
    );
  }
}
