// Dev-only tool: strips the near-white backing out of
// assets/images/ajerni_logo.jpeg so the mark can sit directly on glass/
// colored surfaces without a white card behind it.
//
// Uses a flood fill from the image border instead of a global color
// threshold: the crest has its own light tan/cream decorative disc behind
// it, which is close in color to the outer page background but should
// stay opaque. A global threshold cut both, leaving the disc semi-
// transparent and giving the logo a washed/foggy look over dark
// backgrounds. Flood fill only cuts background-colored pixels that are
// actually *connected* to the outer edge, so the enclosed disc survives.
//
// Run with: dart run tool/make_transparent_logo.dart
import 'dart:collection';
import 'dart:io';
import 'package:image/image.dart' as img;

void main() {
  final srcBytes = File('assets/images/ajerni_logo.jpeg').readAsBytesSync();
  final src = img.decodeJpg(srcBytes)!;
  final w = src.width, h = src.height;

  final corners = [
    src.getPixel(2, 2),
    src.getPixel(w - 3, 2),
    src.getPixel(2, h - 3),
    src.getPixel(w - 3, h - 3),
  ];
  final bgR = corners.map((p) => p.r).reduce((a, b) => a + b) / 4;
  final bgG = corners.map((p) => p.g).reduce((a, b) => a + b) / 4;
  final bgB = corners.map((p) => p.b).reduce((a, b) => a + b) / 4;

  double distAt(int x, int y) {
    final p = src.getPixel(x, y);
    final dr = p.r - bgR, dg = p.g - bgG, db = p.b - bgB;
    return (dr * dr + dg * dg + db * db) / 3;
  }

  // Generous connectivity threshold: anything within this of the sampled
  // background color counts as "background-like" for flood-fill purposes
  // (catches JPEG noise/antialiasing right at the true edge).
  const connectThreshold = 650.0;

  final isBackground = List.generate(h, (_) => List.filled(w, false));
  final visited = List.generate(h, (_) => List.filled(w, false));
  final queue = Queue<List<int>>();

  void seed(int x, int y) {
    if (x < 0 || y < 0 || x >= w || y >= h) return;
    if (visited[y][x]) return;
    visited[y][x] = true;
    if (distAt(x, y) < connectThreshold) {
      isBackground[y][x] = true;
      queue.add([x, y]);
    }
  }

  for (var x = 0; x < w; x++) {
    seed(x, 0);
    seed(x, h - 1);
  }
  for (var y = 0; y < h; y++) {
    seed(0, y);
    seed(w - 1, y);
  }

  while (queue.isNotEmpty) {
    final cur = queue.removeFirst();
    final cx = cur[0], cy = cur[1];
    for (final d in [
      [1, 0],
      [-1, 0],
      [0, 1],
      [0, -1],
    ]) {
      final nx = cx + d[0], ny = cy + d[1];
      if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
      if (visited[ny][nx]) continue;
      visited[ny][nx] = true;
      if (distAt(nx, ny) < connectThreshold) {
        isBackground[ny][nx] = true;
        queue.add([nx, ny]);
      }
    }
  }

  // Feather: pixels within a couple of pixels of the background mask get a
  // soft alpha ramp instead of a hard 0/255 edge.
  const featherLo = 90.0, featherHi = 650.0;
  final out = img.Image(width: w, height: h, numChannels: 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final p = src.getPixel(x, y);
      if (isBackground[y][x]) {
        final d = distAt(x, y);
        final alpha = ((d - featherLo) / (featherHi - featherLo)).clamp(0.0, 1.0);
        out.setPixelRgba(x, y, p.r.toInt(), p.g.toInt(), p.b.toInt(), (alpha * 255).round());
      } else {
        out.setPixelRgba(x, y, p.r.toInt(), p.g.toInt(), p.b.toInt(), 255);
      }
    }
  }

  var minX = w, minY = h, maxX = 0, maxY = 0;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (out.getPixel(x, y).a > 20) {
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
  }
  const margin = 10;
  minX = (minX - margin).clamp(0, w - 1);
  minY = (minY - margin).clamp(0, h - 1);
  maxX = (maxX + margin).clamp(0, w - 1);
  maxY = (maxY + margin).clamp(0, h - 1);
  final cropped = img.copyCrop(out, x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1);

  File('assets/images/ajerni_logo_transparent.png').writeAsBytesSync(img.encodePng(cropped));
  // ignore: avoid_print
  print('wrote assets/images/ajerni_logo_transparent.png (${cropped.width}x${cropped.height})');
}
