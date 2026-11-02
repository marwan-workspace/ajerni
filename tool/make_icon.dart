// Dev-only tool: squares up assets/images/ajerni_logo.jpeg onto a clean
// brand-sand background so flutter_launcher_icons has a proper source to
// generate the real platform app icons from. Run with: dart run tool/make_icon.dart
import 'dart:io';
import 'package:image/image.dart' as img;

void main() {
  final srcBytes = File('assets/images/ajerni_logo.jpeg').readAsBytesSync();
  final src = img.decodeJpg(srcBytes)!;

  const canvasSize = 1024;
  const padding = 72;
  final canvas = img.Image(width: canvasSize, height: canvasSize, numChannels: 3);
  img.fill(canvas, color: img.ColorRgb8(0xE9, 0xCF, 0x9E));

  final maxDim = canvasSize - padding * 2;
  final scale = maxDim / (src.width > src.height ? src.width : src.height);
  final resized = img.copyResize(src, width: (src.width * scale).round(), height: (src.height * scale).round(), interpolation: img.Interpolation.cubic);

  final dx = (canvasSize - resized.width) ~/ 2;
  final dy = (canvasSize - resized.height) ~/ 2;
  img.compositeImage(canvas, resized, dstX: dx, dstY: dy);

  File('assets/images/app_icon_source.png').writeAsBytesSync(img.encodePng(canvas));
  // ignore: avoid_print
  print('wrote assets/images/app_icon_source.png (${canvas.width}x${canvas.height})');
}
