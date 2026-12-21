import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr_pad/hid/hid_service.dart';
import 'package:zephyr_pad/theme.dart';
import 'package:zephyr_pad/ui/controller_screen.dart';

void main() {
  for (final size in const [Size(845, 390), Size(640, 360)]) {
    testWidgets('controller layout ${size.width.toInt()}x${size.height.toInt()}', (t) async {
      await t.binding.setSurfaceSize(size);
      final key = GlobalKey();
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: Z.theme(),
          home: ControllerScreen(service: HidService(), preview: true),
        ),
      ));
      await t.pump();
      expect(t.takeException(), isNull);
      await t.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 2);
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        File('build/layout_${size.width.toInt()}.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(data!.buffer.asUint8List());
      });
    });
  }
}
