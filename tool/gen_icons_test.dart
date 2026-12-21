// Renders the launcher icons and branding PNGs. Run: flutter test tool/gen_icons_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr_pad/ui/widgets/logo.dart';

Future<void> render(String path, int px, {bool glyphOnly = false, double glyphScale = 1.0, bool round = false}) async {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  final size = Size(px.toDouble(), px.toDouble());
  if (round) canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(px / 2)));
  ZephyrLogoPainter(glyphOnly: glyphOnly, glyphScale: glyphScale).paint(canvas, size);
  final img = await rec.endRecording().toImage(px, px);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(data!.buffer.asUint8List());
}

void main() {
  testWidgets('generate icons', (t) async {
    await t.runAsync(() async {
      const res = 'android/app/src/main/res';
      const legacy = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192};
      for (final e in legacy.entries) {
        await render('$res/mipmap-${e.key}/ic_launcher.png', e.value);
        await render('$res/mipmap-${e.key}/ic_launcher_round.png', e.value, round: true);
        // adaptive foreground: 108dp canvas, glyph kept inside the 66dp safe zone
        await render('$res/mipmap-${e.key}/ic_launcher_foreground.png', (e.value * 108 / 48).round(),
            glyphOnly: true, glyphScale: 0.72);
      }
      await render('assets/branding/logo.png', 1024);
    });
  });
}
