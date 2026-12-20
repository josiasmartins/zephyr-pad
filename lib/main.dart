import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'hid/hid_service.dart';
import 'theme.dart';
import 'ui/connect_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Z.bg0,
  ));
  runApp(const ZephyrApp());
}

class ZephyrApp extends StatefulWidget {
  const ZephyrApp({super.key});
  @override
  State<ZephyrApp> createState() => _ZephyrAppState();
}

class _ZephyrAppState extends State<ZephyrApp> {
  final service = HidService();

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
