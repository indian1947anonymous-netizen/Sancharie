// Renders the native launch-screen PNGs from the same vector mark the Flutter
// intro uses, so the native screen and the first Flutter frame match exactly.
//
//   flutter test test/render_assets_test.dart --tags render
//   dart run flutter_native_splash:create
@Tags(['render'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sancharie_splash/splash/sancharie_mark.dart';

Future<void> _render(String path, double canvas, double mark) async {
  final recorder = ui.PictureRecorder();
  final c = Canvas(recorder);
  final offset = (canvas - mark) / 2;
  c.translate(offset, offset);
  SancharieMarkPainter().paint(c, Size.square(mark));
  final image = await recorder.endRecording().toImage(
    canvas.round(),
    canvas.round(),
  );
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  test('render native splash assets', () async {
    // iOS + Android < 12: drawn at 4x, so 768 px == 192 pt/dp on screen.
    await _render('assets/splash/splash_mark.png', 768, 768);
    // Android 12+: 1152 px canvas (288 dp), content inside the 768 px safe
    // circle. 192 dp box like everywhere else; the mark's corners stay in
    // the circle because the design box has margin.
    await _render('assets/splash/splash_mark_android12.png', 1152, 768);
    // Store / README artwork.
    await _render('assets/splash/mark_1024.png', 1024, 1024);
  });
}
